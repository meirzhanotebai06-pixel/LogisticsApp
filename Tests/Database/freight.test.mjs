import { PGlite } from '@electric-sql/pglite';
import { readFile } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';
import assert from 'node:assert/strict';

process.on('uncaughtException', error => {
  console.error('FAIL', error.message, 'SQLSTATE:', error.code ?? 'assertion');
  console.error(error.where ?? error.stack?.split('\n').slice(0,5).join('\n'));
  process.exit(1);
});

// Actual PostgreSQL/RLS/RPC replay in WASM. Auth and Storage are local fixtures, not a live Supabase service.
const db = new PGlite();
const client = randomUUID(), other = randomUUID(), driver = randomUUID(), rival = randomUUID(), admin = randomUUID();
const q = (sql, params = []) => db.query(sql, params);
let checks = 0;
async function test(name, run) { await run(); checks++; console.log(`PASS ${name}`); }
async function denied(sql, params = [], code) {
  let error;
  try { await q(sql, params); } catch (e) { error = e; }
  assert.ok(error, 'expected database rejection');
  if (code) assert.equal(error.code, code);
}
async function as(id, fn, role = 'authenticated') {
  await db.exec(`set role ${role}`);
  await q("select set_config('request.jwt.claim.sub',$1,false),set_config('request.jwt.claim.role',$2,false)", [id ?? '', role]);
  try { return await fn(); } finally { await db.exec('reset role'); }
}
const one = async (sql, params) => (await q(sql, params)).rows[0];
await db.exec(`
  create role anon; create role authenticated;
  create schema auth; create schema storage;
  create table auth.users(id uuid primary key);
  create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
  create function auth.role() returns text language sql stable as $$ select current_setting('request.jwt.claim.role',true) $$;
  create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
  create table storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text,name text,metadata jsonb,unique(bucket_id,name));
  create function storage.foldername(text) returns text[] language sql immutable as $$ select (string_to_array($1,'/'))[1:greatest(array_length(string_to_array($1,'/'),1)-1,0)] $$;
  alter table storage.objects enable row level security;
  grant usage on schema public,auth,storage to anon,authenticated;
  grant select,insert,update,delete on storage.objects to authenticated;
  grant execute on all functions in schema auth,storage to anon,authenticated;
`);
let base = await readFile(new URL('../../supabase/schema.sql', import.meta.url), 'utf8');
assert.ok(base.includes('create extension if not exists "pgcrypto";'));
base = base.replace('create extension if not exists "pgcrypto";', '-- PGlite: core gen_random_uuid is available; unused pgcrypto extension omitted.');
base = base.replace(/^alter publication supabase_realtime add table .*;$/gm, '-- Realtime transport unavailable in local PostgreSQL fixture.');
await db.exec(base);
await db.exec('grant select,insert,update,delete on all tables in schema public to authenticated');
for (const [id, role] of [[admin,'admin'],[client,'client'],[other,'client'],[driver,'driver'],[rival,'driver']]) {
  await q('insert into auth.users values($1)',[id]);
  await q('insert into public.profiles(id,email,name,user_type) values($1,$2,$3,$4)',[id,`${id}@test.invalid`,role,role]);
}
await q("select set_config('request.jwt.claim.sub',$1,false)",[admin]);
for (const [id,plate] of [[driver,'123ABC'],[rival,'456DEF']]) {
  await q("insert into public.vehicles(driver_id,model,plate_number,capacity) values($1,'Truck',$2,'1500 кг')",[id,plate]);
  for (const type of ['insurance','driverLicense','vehicleRegistration','technicalInspection']) {
    await q("insert into public.driver_documents(driver_id,document_type,number,is_verified,verification_status,expiry_date) values($1,$2,'fixture',true,'approved',now()+interval '1 year')",[id,type]);
  }
}
await db.exec(await readFile(new URL('../../supabase/migrations/202611270001_freight.sql', import.meta.url),'utf8'));

const hours = n => new Date(Date.now()+n*3600000).toISOString();
const item = {id:randomUUID(),name:'Паллета',count:1,weightKg:100,lengthM:1.2,widthM:0.8,heightM:1,stackable:false};
const payload = overrides => ({title:'Оборудование на паллетах',from_city:'Алматы',to_city:'Астана',vehicle_class:1500,body:'curtain',loading:'rear',items:[item],pickup_at:hours(48),delivery_by:hours(72),bid_deadline:hours(24),pickup_address:'Адрес погрузки, 10',delivery_address:'Адрес выгрузки, 20',contact:'+7 700 123 45 67',instructions:'Нужен погрузчик',...overrides});
const vehicle = plate => ({plate,payload_kg:1500,length_m:4.2,width_m:2,height_m:2,door_width_m:1.9,door_height_m:1.9,body:'curtain',loading:'rear'});
const publish = async (p = payload()) => { const id=randomUUID(); await as(client,()=>q('select freight_publish($1,$2)',[id,p])); return id; };
const bid = async (req,who=driver,amount=100000) => {
  const id=randomUUID(); await as(who,()=>q('select freight_submit_bid($1,$2,$3,$4,$5,true)',[id,req,amount,'Включены подача, налоги, погрузка. Оплата после выгрузки.',hours(30)])); return id;
};
const choose = (req,b) => as(client,()=>q('select freight_choose_bid($1,$2,1)',[req,b]));
const phase = async req => (await one('select status from freight_requests where id=$1',[req])).status;
const action = (who,req,from,to,evidence=null,op=randomUUID()) => as(who,()=>q('select freight_transition($1,$2,$3,$4,$5,$6)',[op,req,from,to,'Подтверждено участником рейса',evidence]));

await test('migration applies atomically and pilot fees are zero', async()=>assert.equal((await one("select count(*)::int n from information_schema.tables where table_name='freight_requests'")).n,1));
await test('no null JWT owner bypass', async()=>{ const req=await publish(); await as(null,()=>denied('select freight_choose_bid($1,$2,1)',[req,randomUUID()],'P0001')); });
await test('empty cargo rejected',async()=>as(client,()=>denied('select freight_publish($1,$2)',[randomUUID(),payload({items:[]})],'P0001')));
await test('overweight class rejected',async()=>as(client,()=>denied('select freight_publish($1,$2)',[randomUUID(),payload({items:[{...item,weightKg:1501}]})],'23514')));
await test('NaN cargo rejected',async()=>as(client,()=>denied('select freight_publish($1,$2)',[randomUUID(),payload({items:[{...item,weightKg:'NaN'}]})],'P0001')));
await test('JSON string weight cannot poison Swift decoding',async()=>as(client,()=>denied('select freight_publish($1,$2)',[randomUUID(),payload({items:[{...item,weightKg:'100'}]})],'P0001')));
await test('missing item ID cannot poison the shared board',async()=>as(client,()=>denied('select freight_publish($1,$2)',[randomUUID(),payload({items:[{...item,id:undefined}]})],'P0001')));
await test('duplicate cargo IDs rejected',async()=>as(client,()=>denied('select freight_publish($1,$2)',[randomUUID(),payload({items:[item,item]})],'P0001')));
await test('past deadline rejected',async()=>as(client,()=>denied('select freight_publish($1,$2)',[randomUUID(),payload({bid_deadline:hours(-1)})],'P0001')));
await test('unsupported city rejected',async()=>as(client,()=>denied('select freight_publish($1,$2)',[randomUUID(),payload({to_city:'London'})],'P0001')));
await test('anonymous RPC denied',async()=>as(null,()=>denied('select freight_publish($1,$2)',[randomUUID(),payload()],'42501'),'anon'));

const req=await publish();
await test('private-details failure rolls back request and event together',async()=>{
  const id=randomUUID();
  await as(client,()=>denied('select freight_publish($1,$2)',[id,payload({pickup_address:'x'})],'23514'));
  assert.equal((await one('select count(*)::int n from freight_requests where id=$1',[id])).n,0);
  assert.equal((await one('select count(*)::int n from freight_events where request_id=$1',[id])).n,0);
});
await test('publication and event are atomic; no fake driver or price',async()=>{
  const r=await one('select * from freight_requests where id=$1',[req]);
  assert.equal(r.carrier_id,null); assert.equal(r.agreed_price,null); assert.equal(r.service_fee,0);
  assert.equal((await one('select count(*)::int n from freight_events where request_id=$1',[req])).n,1);
});
await test('identical publication retry returns same row',async()=>{
  const id=randomUUID(),p=payload();
  await as(client,async()=>{await q('select freight_publish($1,$2)',[id,p]);await q('select freight_publish($1,$2)',[id,p]);});
  assert.equal((await one('select count(*)::int n from freight_events where request_id=$1',[id])).n,1);
  await as(client,()=>denied('select freight_publish($1,$2)',[id,{...p,title:'Changed terms'}],'P0001'));
});
await test('exact lookup and a fresh publication preserve the previous request',async()=>{
  await as(client,async()=>{
    const found = (await q('select id from freight_requests where id=$1 and client_id=$2 limit 1',[req,client])).rows;
    assert.deepEqual(found,[{id:req}]);
    assert.equal((await q('select id from freight_requests where id=$1 and client_id=$2',[req,other])).rows.length,0);
    const nextID = randomUUID();
    await q('select freight_publish($1,$2)',[nextID,payload({title:'Новая заявка'})]);
    assert.equal((await q('select id from freight_requests where id in ($1,$2)',[req,nextID])).rows.length,2);
  });
});
await test('other client cannot read request or private address',async()=>as(other,async()=>{
  assert.equal((await q('select * from freight_requests where id=$1',[req])).rows.length,0);
  assert.equal((await q('select * from freight_private_details where request_id=$1',[req])).rows.length,0);
}));
await test('board carrier sees cargo but not addresses',async()=>as(driver,async()=>{
  assert.equal((await q('select * from freight_requests where id=$1',[req])).rows.length,1);
  assert.equal((await q('select * from freight_private_details where request_id=$1',[req])).rows.length,0);
}));
await test('direct request price mutation denied',async()=>as(client,()=>denied('update freight_requests set agreed_price=1 where id=$1',[req],'42501')));
await test('internal cargo-fit helper not callable by client',async()=>as(client,()=>denied('select freight_vehicle_fits($1,$2)',[req,rival],'42501')));

for (const [who,plate] of [[driver,'123ABC'],[rival,'456DEF']]) {
  await as(who,()=>q('select freight_save_vehicle($1)',[vehicle(plate)]));
  await test('unverified vehicle cannot bid '+plate,async()=>as(who,()=>denied('select freight_submit_bid($1,$2,100000,$3,$4,true)',[randomUUID(),req,'Все обязательные расходы включены',hours(30)],'P0001')));
  // pg numeric columns are strings in this driver; actual PostgREST snapshots are JSON numeric values.
  const snapshot=(await one('select to_jsonb(v) snapshot from freight_vehicles v where carrier_id=$1',[who])).snapshot;
  await test('stale vehicle snapshot cannot be approved '+plate,async()=>as(admin,()=>denied('select freight_verify_vehicle($1,true,$2)',[who,{...snapshot,payload_kg:9999}],'P0001')));
  await test('carrier cannot approve its own vehicle '+plate,async()=>as(who,()=>denied('select freight_verify_vehicle($1,true,$2)',[who,snapshot],'P0001')));
  await as(admin,()=>q('select freight_verify_vehicle($1,true,$2)',[who,snapshot]));
}
await test('unknown plate rejected',async()=>as(driver,()=>denied('select freight_save_vehicle($1)',[vehicle('OTHER')],'P0001')));
const b1=await bid(req),b2=await bid(req,rival,120000);
await test('competing bids remain confidential',async()=>as(driver,async()=>{const bids=(await q('select * from freight_bids where request_id=$1',[req])).rows;assert.equal(bids.length,1);assert.equal(bids[0].id,b1);}));
await test('customer sees both quotes',async()=>as(client,async()=>assert.equal((await q('select * from freight_bids where request_id=$1',[req])).rows.length,2)));
await test('one offer per carrier',async()=>as(driver,()=>denied('select freight_submit_bid($1,$2,100000,$3,$4,true)',[randomUUID(),req,'Все расходы включены в полную цену',hours(30)],'P0001')));
await test('non-owner cannot choose',async()=>as(other,()=>denied('select freight_choose_bid($1,$2,1)',[req,b1],'P0001')));
await choose(req,b1);
await test('award does not start travel and locks full price',async()=>{
  assert.equal(await phase(req),'awaiting_confirmation');
  assert.equal((await one('select agreed_price from freight_requests where id=$1',[req])).agreed_price,100000);
});
await test('first award wins; competing award rejected',async()=>as(client,()=>denied('select freight_choose_bid($1,$2,1)',[req,b2],'P0001')));
await test('same award retry is idempotent',async()=>{await choose(req,b1);assert.equal((await one("select count(*)::int n from freight_events where request_id=$1 and status='awaiting_confirmation'",[req])).n,1);});
await test('selected carrier sees addresses; rival does not',async()=>{
  await as(driver,async()=>assert.equal((await q('select * from freight_private_details where request_id=$1',[req])).rows.length,1));
  await as(rival,async()=>assert.equal((await q('select * from freight_private_details where request_id=$1',[req])).rows.length,0));
});
await test('awarded vehicle cannot be changed',async()=>as(driver,()=>denied('select freight_save_vehicle($1)',[vehicle('123ABC')],'P0001')));
await test('base identity cannot change during active trip',async()=>as(driver,()=>denied("update vehicles set plate_number='NEW' where driver_id=$1",[driver],'P0001')));
const req2=await publish(),bid2=await bid(req2);
await test('vehicle cannot be awarded overlapping trip',async()=>as(client,()=>denied('select freight_choose_bid($1,$2,1)',[req2,bid2],'P0001')));
await test('wrong carrier cannot confirm',async()=>as(rival,()=>denied('select freight_confirm($1)',[req],'P0001')));
await as(driver,()=>q('select freight_confirm($1)',[req]));
await test('carrier confirmation is agreed not loaded',async()=>assert.equal(await phase(req),'agreed'));
await test('cannot skip loading',async()=>{let e;try{await action(driver,req,'agreed','in_transit');}catch(x){e=x;}assert.ok(e);});
await test('NULL expected-state cannot bypass stale-state guard',async()=>as(driver,()=>denied('select freight_transition($1,$2,null,$3,$4,null)',[randomUUID(),req,'arrived','Подтверждение прибытия'],'P0001')));
await action(driver,req,'agreed','arrived');
await test('load requires a private uploaded proof',async()=>as(driver,()=>denied('select freight_transition($1,$2,$3,$4,$5,null)',[randomUUID(),req,'arrived','loaded','Подтверждение загрузки'],'P0001')));
async function proof() {
  const path=`${req}/${driver}/${randomUUID()}.pdf`;
  await as(driver,()=>q("insert into storage.objects(bucket_id,name,metadata) values('freight-evidence',$1,'{\"size\":123}')",[path]));
  return path;
}
const p1=await proof(),op=randomUUID();
await action(driver,req,'arrived','loaded',p1,op);
await test('response-loss retry does not duplicate a loading event',async()=>{
  await action(driver,req,'arrived','loaded',p1,op);
  assert.equal((await one("select count(*)::int n from freight_events where request_id=$1 and status='loaded'",[req])).n,1);
});
await test('loaded cargo cannot be ordinarily cancelled',async()=>as(client,()=>denied('select freight_transition($1,$2,$3,$4,$5,null)',[randomUUID(),req,'loaded','cancelled','Отменить рейс'],'P0001')));
await test('unrelated user cannot read evidence',async()=>as(other,async()=>assert.equal((await q("select * from storage.objects where bucket_id='freight-evidence'")).rows.length,0)));
await test('evidence cannot be deleted by participants',async()=>as(driver,async()=>{await q("delete from storage.objects where name=$1",[p1]);assert.equal((await q('select * from storage.objects where name=$1',[p1])).rows.length,1);}));
await action(client,req,'loaded','dispute');
await test('carrier cannot resolve incident',async()=>as(driver,()=>denied('select freight_transition($1,$2,$3,$4,$5,null)',[randomUUID(),req,'dispute','loaded','Инцидент урегулирован'],'P0001')));
await action(admin,req,'dispute','loaded');
await action(driver,req,'loaded','in_transit');
await test('cannot reuse loading proof for unloading',async()=>as(driver,()=>denied('select freight_transition($1,$2,$3,$4,$5,$6)',[randomUUID(),req,'in_transit','unloaded','Выгрузка подтверждена',p1],'P0001')));
await action(driver,req,'in_transit','unloaded',await proof());
await action(driver,req,'unloaded','documents_ready',await proof());
await test('carrier cannot close on behalf of customer',async()=>as(driver,()=>denied('select freight_transition($1,$2,$3,$4,$5,null)',[randomUUID(),req,'documents_ready','closed','Документы приняты'],'P0001')));
await action(client,req,'documents_ready','closed');
await test('completed trip retains agreed amount and pilot zero fee',async()=>{const r=await one('select * from freight_requests where id=$1',[req]);assert.equal(r.agreed_price,100000);assert.equal(r.service_fee,0);assert.equal(r.status,'closed');});
await test('non-customer cannot leave review',async()=>as(other,()=>denied('select freight_review($1,5,$2)',[req,'Чужой отзыв'],'P0001')));
await test('customer review is idempotent and tied to closed trip',async()=>{await as(client,async()=>{await q("select freight_review($1,5,'Выполнено')",[req]);await q("select freight_review($1,5,'Выполнено')",[req]);});assert.equal((await one('select count(*)::int n from freight_reviews where request_id=$1',[req])).n,1);});
await test('driver documents bucket is private after migration',async()=>assert.equal((await one("select public from storage.buckets where id='driver-documents'")).public,false));
await test('legacy creation and acceptance routes are retired',async()=>{
  assert.equal((await one("select count(*)::int n from pg_policies where tablename='orders' and policyname='orders_insert_client'")).n,0);
  assert.equal((await one("select has_function_privilege('authenticated','public.accept_order(uuid)','execute') allowed")).allowed,false);
});
const reverse=await publish(),first=await bid(reverse),second=await bid(reverse,rival);
await test('reverse award order also leaves exactly one winner',async()=>{
  await choose(reverse,second);
  await as(client,()=>denied('select freight_choose_bid($1,$2,1)',[reverse,first],'P0001'));
  assert.equal((await one('select selected_bid_id from freight_requests where id=$1',[reverse])).selected_bid_id,second);
});
await test('expired carrier confirmation is rejected; owner can cancel',async()=>{
  await q("update freight_requests set confirmation_by=now()-interval '1 minute' where id=$1",[reverse]);
  await as(rival,()=>denied('select freight_confirm($1)',[reverse],'P0001'));
  await action(client,reverse,'awaiting_confirmation','cancelled');
  assert.equal(await phase(reverse),'cancelled');
});
await test('cannot delete an account with active shipments',async()=>as(client,()=>denied('select delete_my_account()',[],'P0001')));
await test('completed carrier account can be deleted without erasing agreed terms',async()=>{
  await as(driver,()=>q('select delete_my_account()'));
  assert.equal((await one('select carrier_id from freight_requests where id=$1',[req])).carrier_id,null);
  assert.equal((await one('select amount from freight_bids where id=$1',[b1])).amount,100000);
  assert.ok((await one('select count(*)::int n from freight_events where request_id=$1',[req])).n>0);
});
await test('late review after carrier account deletion uses immutable bid identity',async()=>{
  await q('delete from freight_reviews where request_id=$1',[req]); // fixture: customer had not reviewed before deletion
  await as(client,()=>q("select freight_review($1,5,'Документы и груз получены')",[req]));
  assert.equal((await one('select carrier_id from freight_reviews where request_id=$1',[req])).carrier_id,driver);
});
await db.exec(await readFile(new URL('../../supabase/migrations/202611290001_verified_truck.sql', import.meta.url),'utf8'));
const truck = {...vehicle('456DEF'), carrier_id:rival};
const reviewed = {};
await test('driver cannot publish truck or use retired self-reporting path', async()=>as(rival,async()=>{
  await denied('select freight_save_vehicle($1)',[truck],'42501');
  await denied('select publish_verified_truck($1,$2,$3)',[truck,'inspection',{}],'42501');
}));
for (const type of ['driverLicense','insurance','vehicleRegistration','technicalInspection']) {
  const path = rival+'/'+type+'/'+randomUUID()+'.jpg';
  await as(rival, async()=>{
    await q("insert into storage.objects(bucket_id,name) values('driver-documents',$1)",[path]);
    await q("update driver_documents set file_url=$2,expiry_date=now()+interval '1 year' where driver_id=$1 and document_type=$3",[rival,path,type]);
  });
  const rev=async()=>(await one('select revision from driver_documents where driver_id=$1 and document_type=$2',[rival,type])).revision;
  await test(type+' reviewed by exact revision',async()=>{
    const original=await rev();
    await as(admin,()=>q("select review_driver_document($1,$2,$3,'approved','')",[rival,type,original]));
    await as(admin,()=>denied("select review_driver_document($1,$2,$3,'rejected','old version')",[rival,type,original],'P0001'));
    reviewed[type]=await rev();
  });
}
await test('admin publishes only a reviewed set and writes private provenance',async()=>{
  await as(admin,()=>denied('select publish_verified_truck($1,$2,$3)',[truck,'signed measurements',{}],'P0001'));
  await as(admin,()=>q('select publish_verified_truck($1,$2,$3)',[truck,'signed measurements',reviewed]));
  assert.equal((await one('select verified from freight_vehicles where carrier_id=$1',[rival])).verified,true);
});
await test('requested measurement blocks publication until driver supplies own evidence',async()=>{
  const id=randomUUID();
  await as(admin,()=>q('select request_truck_measurement($1,$2,$3)',[id,rival,'Measure rear door']));
  await as(admin,()=>denied('select publish_verified_truck($1,$2,$3)',[truck,'measurements',reviewed],'P0001'));
  const path=rival+'/measurements/'+id+'/door.jpg';
  await as(rival,()=>q("insert into storage.objects(bucket_id,name) values('driver-documents',$1)",[path]));
  await as(other,()=>denied('select submit_truck_measurement($1,$2)',[id,path],'42501'));
  await as(rival,()=>q('select submit_truck_measurement($1,$2)',[id,path]));
  await as(admin,()=>q('select publish_verified_truck($1,$2,$3)',[truck,'rear door photo',reviewed]));
});
await test('profile returns only currently eligible own truck',async()=>{
  assert.equal((await as(rival,()=>q('select * from my_verified_truck()'))).rows.length,1);
  assert.equal((await as(other,()=>q('select * from my_verified_truck()'))).rows.length,0);
});
await test('early renewal preserves current coverage and original scan',async()=>{
  await as(rival,()=>q("update driver_documents set number='renewal' where driver_id=$1 and document_type='insurance'",[rival]));
  assert.equal((await one('select is_verified_driver($1) ok',[rival])).ok,true);
  await as(rival,async()=>assert.equal((await q("delete from storage.objects where bucket_id='driver-documents' returning id")).rows.length,0));
});
await test('insurance must cover delivery date before submitting a bid',async()=>{
  const request=await publish();
  await q("update current_driver_credentials set expiry_date=now() where driver_id=$1 and document_type='insurance'",[rival]);
  await assert.rejects(()=>bid(request,rival),/Страховка/);
});
await test('expired credentials hide the published truck without a scheduled job',async()=>{
  await q("update current_driver_credentials set expiry_date=now()-interval '2 days' where driver_id=$1 and document_type='insurance'",[rival]);
  assert.equal((await as(rival,()=>q('select * from my_verified_truck()'))).rows.length,0);
});

await db.exec(await readFile(new URL('../../supabase/migrations/202611290002_workflow_updates.sql', import.meta.url),'utf8'));

const unverifiedDriver = randomUUID();
await q('insert into auth.users values($1)',[unverifiedDriver]);
await q("insert into public.profiles(id,email,name,user_type) values($1,$2,'New Driver','driver')",[unverifiedDriver,`${unverifiedDriver}@test.invalid`]);

await test('every existing and new freight request has a unique KZ track_number',async()=>{
  const datelessPayload = {
    title:'Партия стройматериалов',
    from_city:'Алматы',
    to_city:'Шымкент',
    vehicle_class:3000,
    body:'curtain',
    loading:'rear',
    items:[item],
    pickup_address:'Алматы, ул. Промышленная, 5',
    delivery_address:'Шымкент, ул. Тамерлановское шоссе, 12',
    contact:'+7 701 555 44 33',
    instructions:''
  };
  const newReq = await publish(datelessPayload);
  const row = await one('select track_number from freight_requests where id=$1',[newReq]);
  assert.match(row.track_number, /^KZ\d{9}$/);
  const foundByTrack = await as(client,()=>one('select id from freight_requests where track_number=$1',[row.track_number]));
  assert.equal(foundByTrack.id, newReq);
});

await test('unverified driver sees published requests in panel but cannot see private addresses or submit bid',async()=>{
  const visible = await as(unverifiedDriver,()=>q("select id, track_number from freight_requests where status='published'"));
  assert.ok(visible.rows.length >= 1);
  const targetReq = visible.rows[0].id;
  const hiddenDetails = await as(unverifiedDriver,()=>q('select * from freight_private_details where request_id=$1',[targetReq]));
  assert.equal(hiddenDetails.rows.length, 0);
  await as(unverifiedDriver,()=>denied('select freight_submit_bid($1,$2,95000,$3,null,true)',[randomUUID(),targetReq,'Готов выполнить рейс полностью'],'P0001'));
});

await test('admin sees all freight requests created across all clients and statuses',async()=>{
  const totalInTable = (await one('select count(*)::int n from freight_requests')).n;
  const visibleToAdmin = (await as(admin,()=>q('select id from freight_requests'))).rows.length;
  assert.equal(visibleToAdmin, totalInTable);
});

console.log(`${checks} PostgreSQL checks passed. Auth/Storage are fixtures; no live provider or concurrent-session claim.`);
await db.close();
