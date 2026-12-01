begin;

alter table public.driver_documents add column revision uuid not null default gen_random_uuid();
alter table public.freight_vehicles add column revision uuid not null default gen_random_uuid();
create table public.truck_review_history (
    revision uuid primary key, carrier_id uuid not null, reviewer uuid not null,
    reviewed_at timestamptz not null default now(), source text not null, documents jsonb not null
);
alter table public.truck_review_history enable row level security;
revoke all on public.truck_review_history from public,anon,authenticated;
drop policy if exists driver_docs_update_own on storage.objects;
drop policy if exists driver_docs_delete_own on storage.objects;
revoke execute on function public.freight_save_vehicle(jsonb),public.freight_verify_vehicle(uuid,boolean,jsonb) from public,anon,authenticated;
update public.freight_vehicles set verified=false;

-- Keep the reviewed copy while a renewal for the same vehicle is being checked.
create table public.current_driver_credentials (
    driver_id uuid not null references public.profiles(id) on delete cascade,
    document_type text not null, revision uuid not null, expiry_date timestamptz,
    file_path text not null, plate text not null, primary key(driver_id,document_type)
);
alter table public.current_driver_credentials enable row level security;
revoke all on public.current_driver_credentials from public,anon,authenticated;
grant select on public.current_driver_credentials to authenticated;
create policy credential_read on public.current_driver_credentials for select
using(driver_id=auth.uid() or public.is_admin());

create function public.version_driver_document() returns trigger language plpgsql security definer set search_path=public as $$
begin
    new.revision := gen_random_uuid();
    if new.is_verified then
        insert into public.current_driver_credentials(driver_id,document_type,revision,expiry_date,file_path,plate)
        select new.driver_id,new.document_type,new.revision,new.expiry_date,new.file_url,upper(trim(plate_number))
        from public.vehicles where driver_id=new.driver_id
        on conflict(driver_id,document_type) do update set revision=excluded.revision,
            expiry_date=excluded.expiry_date,file_path=excluded.file_path,plate=excluded.plate;
        -- A new basis invalidates outstanding bids while retaining confirmed physical dimensions for routine renewal.
        update public.freight_vehicles set revision=gen_random_uuid(),
            verified=verified and new.document_type not in ('vehicleRegistration','technicalInspection')
        where carrier_id=new.driver_id;
    elsif new.document_type='vehicleRegistration' or (tg_op='UPDATE' and old.is_verified and new.verification_status='rejected') then
        delete from public.current_driver_credentials where driver_id=new.driver_id and document_type=new.document_type;
        update public.freight_vehicles set verified=false where carrier_id=new.driver_id;
    end if;
    return new;
end;
$$;
create trigger version_driver_document before insert or update on public.driver_documents
for each row execute function public.version_driver_document();

create or replace function public.is_verified_driver(p_driver_id uuid) returns boolean
language sql stable security definer set search_path=public as $$
    select count(*)=4 from public.current_driver_credentials d
    join public.vehicles v on v.driver_id=d.driver_id and upper(trim(v.plate_number))=d.plate
    where d.driver_id=p_driver_id and (d.document_type='vehicleRegistration' and d.expiry_date is null
      or (d.expiry_date at time zone 'Asia/Almaty')::date >= (now() at time zone 'Asia/Almaty')::date)
$$;

create table public.document_review_history (
    revision uuid not null, driver_id uuid not null references public.profiles(id) on delete cascade,
    reviewer uuid not null, status text not null, reason text, reviewed_at timestamptz not null default now(),
    document jsonb not null, primary key(revision)
);
alter table public.document_review_history enable row level security;
revoke all on public.document_review_history from public,anon,authenticated;

create function public.review_driver_document(p_driver uuid,p_type text,p_revision uuid,p_status text,p_reason text)
returns void language plpgsql security definer set search_path=public as $$
declare d public.driver_documents;
begin
    if not public.is_admin() then raise insufficient_privilege; end if;
    select * into strict d from public.driver_documents where driver_id=p_driver and document_type=p_type for update;
    if d.revision is distinct from p_revision then raise exception 'Документ изменился. Обновите данные.'; end if;
    if p_status='approved' then
        if not exists(select 1 from storage.objects where bucket_id='driver-documents'
            and name=case when d.file_url like 'https://%/storage/v1/object/public/driver-documents/%'
                then split_part(d.file_url,'/storage/v1/object/public/driver-documents/',2) else d.file_url end and split_part(name,'/',1)=p_driver::text and split_part(name,'/',2)=p_type)
            or (p_type<>'vehicleRegistration' and d.expiry_date is null)
            or (d.expiry_date at time zone 'Asia/Almaty')::date < (now() at time zone 'Asia/Almaty')::date
        then raise exception 'Проверьте вложение и срок действия.'; end if;
    elsif p_status is distinct from 'rejected' or nullif(trim(p_reason),'') is null then raise exception 'Укажите причину возврата.'; end if;
    insert into public.document_review_history(revision,driver_id,reviewer,status,reason,document)
    values(d.revision,p_driver,auth.uid(),p_status,nullif(trim(p_reason),''),to_jsonb(d));
    update public.driver_documents set is_verified=(p_status='approved'),verification_status=p_status,
        verified_at=now(),rejection_reason=case when p_status='rejected' then trim(p_reason) end where id=d.id;
end;
$$;
-- Drivers may edit their submissions. Admin decisions go through the version-checked operation.
drop policy documents_update_own_or_admin on public.driver_documents;
create policy documents_update_own on public.driver_documents for update to authenticated
using(driver_id=auth.uid() and public.is_driver()) with check(driver_id=auth.uid() and public.is_driver());

create table public.truck_measurements (
    id uuid primary key default gen_random_uuid(), carrier_id uuid not null references public.profiles(id) on delete cascade,
    plate text not null, question text not null check(length(trim(question)) between 3 and 500),
    file_path text, created_at timestamptz not null default now()
);
alter table public.truck_measurements enable row level security;
grant select on public.truck_measurements to authenticated;
revoke insert,update,delete on public.truck_measurements from public,anon,authenticated;
create policy measurements_read on public.truck_measurements for select using(carrier_id=auth.uid() or public.is_admin());
create function public.request_truck_measurement(p_id uuid,p_carrier uuid,p_question text) returns void
language plpgsql security definer set search_path=public as $$
begin
    if not public.is_admin() then raise insufficient_privilege; end if;
    insert into public.truck_measurements(id,carrier_id,plate,question)
    select p_id,driver_id,upper(trim(plate_number)),p_question from public.vehicles where driver_id=p_carrier;
    if not found then raise exception 'Машина не найдена'; end if;
end;
$$;
create function public.submit_truck_measurement(p_id uuid,p_path text) returns void
language plpgsql security definer set search_path=public as $$
begin
    if not exists(select 1 from storage.objects where bucket_id='driver-documents' and name=p_path
        and split_part(name,'/',1)=auth.uid()::text and split_part(name,'/',2)='measurements' and split_part(name,'/',3)=p_id::text)
    then raise insufficient_privilege; end if;
    update public.truck_measurements m set file_path=p_path from public.vehicles v
    where m.id=p_id and m.carrier_id=auth.uid() and v.driver_id=m.carrier_id and upper(trim(v.plate_number))=m.plate
      and (m.file_path is null or m.file_path=p_path);
    if not found then raise exception 'Документ изменился. Обновите данные.'; end if;
end;
$$;
revoke all on function public.request_truck_measurement(uuid,uuid,text),public.submit_truck_measurement(uuid,text) from public,anon;
grant execute on function public.request_truck_measurement(uuid,uuid,text),public.submit_truck_measurement(uuid,text) to authenticated;

create function public.publish_verified_truck(p_vehicle jsonb,p_source text,p_documents jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare carrier uuid := (p_vehicle->>'carrier_id')::uuid; rev uuid:=gen_random_uuid(); plate_value text;
begin
    if not public.is_admin() then raise insufficient_privilege; end if;
    select upper(trim(plate_number)) into strict plate_value from public.vehicles where driver_id=carrier for update;
    perform 1 from public.driver_documents where driver_id=carrier order by document_type for update;
    if (select jsonb_object_agg(document_type,revision) from public.current_driver_credentials where driver_id=carrier) is distinct from p_documents
       or not public.is_verified_driver(carrier) or plate_value is distinct from upper(trim(p_vehicle->>'plate'))
       or nullif(trim(p_source),'') is null then raise exception 'Проверьте документы, госномер и источник размеров.'; end if;
    if exists(select 1 from public.truck_measurements where carrier_id=carrier and plate=plate_value and file_path is null)
    then raise exception 'Дождитесь запрошенных замеров.'; end if;
    if exists(select 1 from public.freight_requests where carrier_id=carrier and status not in ('published','closed','cancelled')) then
        raise exception 'Сначала завершите назначенный рейс.'; end if;
    insert into public.freight_vehicles (carrier_id,plate,payload_kg,length_m,width_m,height_m,door_width_m,door_height_m,body,loading,verified,revision)
    values(carrier,plate_value,(p_vehicle->>'payload_kg')::numeric,(p_vehicle->>'length_m')::numeric,
        (p_vehicle->>'width_m')::numeric,(p_vehicle->>'height_m')::numeric,(p_vehicle->>'door_width_m')::numeric,
        (p_vehicle->>'door_height_m')::numeric,p_vehicle->>'body',p_vehicle->>'loading',true,rev)
    on conflict(carrier_id) do update set plate=excluded.plate,payload_kg=excluded.payload_kg,length_m=excluded.length_m,
        width_m=excluded.width_m,height_m=excluded.height_m,door_width_m=excluded.door_width_m,door_height_m=excluded.door_height_m,
        body=excluded.body,loading=excluded.loading,verified=true,revision=rev;
    insert into public.truck_review_history(revision,carrier_id,reviewer,source,documents)
    select rev,carrier,auth.uid(),trim(p_source),jsonb_object_agg(document_type,revision) from public.current_driver_credentials where driver_id=carrier;
end;
$$;
revoke all on function public.publish_verified_truck(jsonb,text,jsonb),public.review_driver_document(uuid,text,uuid,text,text) from public,anon;
grant execute on function public.publish_verified_truck(jsonb,text,jsonb),public.review_driver_document(uuid,text,uuid,text,text) to authenticated;
create function public.guard_trip_coverage() returns trigger language plpgsql security definer set search_path=public as $$
declare carrier uuid; deadline timestamptz;
begin
    if tg_table_name='freight_bids' then
        carrier:=new.carrier_id;
        select delivery_by into deadline from public.freight_requests where id=new.request_id;
    else
        if new.status=old.status or new.status not in ('awaiting_confirmation','agreed','loaded') then return new; end if;
        carrier:=new.carrier_id; deadline:=new.delivery_by;
    end if;
    perform 1 from public.freight_vehicles where carrier_id=carrier for update;
    if not public.is_verified_driver(carrier) or not exists(select 1 from public.current_driver_credentials
        where driver_id=carrier and document_type='insurance' and
        (expiry_date at time zone 'Asia/Almaty')::date >= (deadline at time zone 'Asia/Almaty')::date)
    then raise exception 'Страховка должна покрывать весь рейс.'; end if;
    return new;
end;
$$;
create trigger bid_coverage before insert on public.freight_bids for each row execute function public.guard_trip_coverage();
create trigger trip_coverage before update of status on public.freight_requests for each row execute function public.guard_trip_coverage();

alter table public.freight_vehicles drop constraint freight_vehicles_check,
    drop constraint freight_vehicles_check1;
alter table public.freight_vehicles add constraint truck_opening check (
    case when body='flatbed' then door_width_m>=0 and door_height_m>=0
    when loading='rear' then door_width_m>0 and door_width_m<=width_m and door_height_m>0 and door_height_m<=height_m
    when loading='side' then door_width_m>0 and door_width_m<=length_m and door_height_m>0 and door_height_m<=height_m
    else door_width_m>0 and door_width_m<=length_m and door_height_m>0 and door_height_m<=width_m end);
create or replace function public.freight_vehicle_fits(p_request uuid,p_carrier uuid) returns boolean
language plpgsql stable security definer set search_path=public as $$
declare r public.freight_requests; v public.freight_vehicles; x jsonb; a numeric; b numeric; c numeric; vol numeric:=0; footprint numeric:=0;
begin
    select * into r from public.freight_requests where id=p_request;
    select * into v from public.freight_vehicles where carrier_id=p_carrier;
    if r.id is null or v.carrier_id is null or not v.verified or r.weight_kg>v.payload_kg or r.body<>v.body or r.loading<>v.loading then return false; end if;
    for x in select value from jsonb_array_elements(r.items) loop
        a:=(x->>'lengthM')::numeric; b:=(x->>'widthM')::numeric; c:=(x->>'heightM')::numeric;
        if not ((a<=v.length_m and b<=v.width_m) or (b<=v.length_m and a<=v.width_m)) or c>v.height_m then return false; end if;
        if v.body<>'flatbed' and v.loading in ('rear','side') and (least(a,b)>v.door_width_m or c>v.door_height_m) then return false; end if;
        if v.body<>'flatbed' and v.loading='top' and not ((a<=v.door_width_m and b<=v.door_height_m)
            or (b<=v.door_width_m and a<=v.door_height_m)) then return false; end if;
        vol:=vol+a*b*c*(x->>'count')::integer;
        if not (x->>'stackable')::boolean then footprint:=footprint+a*b*(x->>'count')::integer; end if;
    end loop;
    return vol<=v.length_m*v.width_m*v.height_m and footprint<=v.length_m*v.width_m;
end;
$$;


create function public.my_verified_truck() returns setof public.freight_vehicles language sql stable security definer set search_path=public as $$
    select v.* from public.freight_vehicles v where carrier_id=auth.uid() and verified and public.is_verified_driver(auth.uid())
$$;
revoke all on function public.my_verified_truck() from public,anon;
grant execute on function public.my_verified_truck() to authenticated;
commit;
