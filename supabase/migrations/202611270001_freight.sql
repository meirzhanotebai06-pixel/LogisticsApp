-- Apply AFTER schema.sql. Additive migration: legacy orders, amounts and events remain readable.
-- New freight data can be mutated only through the RPCs below; caller IDs and prices are never trusted.
begin;

create table public.freight_vehicles (
    carrier_id uuid primary key references public.profiles(id) on delete cascade,
    plate text not null check (length(trim(plate)) between 1 and 30),
    payload_kg numeric not null check (payload_kg > 0 and payload_kg <= 10000),
    length_m numeric not null check (length_m > 0 and length_m <= 20),
    width_m numeric not null check (width_m > 0 and width_m <= 5),
    height_m numeric not null check (height_m > 0 and height_m <= 5),
    door_width_m numeric not null check (door_width_m > 0 and door_width_m <= width_m),
    door_height_m numeric not null check (door_height_m > 0 and door_height_m <= height_m),
    body text not null check (body in ('curtain','box','flatbed')),
    loading text not null check (loading in ('rear','side','top')),
    verified boolean not null default false
);

create table public.freight_requests (
    id uuid primary key,
    client_id uuid not null references public.profiles(id) on delete cascade,
    title text not null check (length(trim(title)) between 3 and 160),
    from_city text not null check (length(trim(from_city)) between 2 and 100),
    to_city text not null check (length(trim(to_city)) between 2 and 100),
    vehicle_class integer not null check (vehicle_class in (1500,3000,5000,10000)),
    body text not null check (body in ('curtain','box','flatbed')),
    loading text not null check (loading in ('rear','side','top')),
    items jsonb not null check (jsonb_typeof(items) = 'array' and jsonb_array_length(items) between 1 and 20),
    weight_kg numeric not null check (weight_kg > 0 and weight_kg <= vehicle_class),
    pickup_at timestamptz not null,
    delivery_by timestamptz not null check (delivery_by > pickup_at),
    bid_deadline timestamptz not null check (bid_deadline <= pickup_at),
    created_at timestamptz not null default now(),
    status text not null default 'published' check (status in ('published','awaiting_confirmation','agreed','arrived','loaded','in_transit','unloaded','documents_ready','closed','cancelled','dispute')),
    version integer not null default 1 check (version > 0),
    selected_bid_id uuid,
    carrier_id uuid references public.profiles(id) on delete set null,
    agreed_price integer check (agreed_price > 0 and agreed_price <= 100000000),
    service_fee integer not null default 0 check (service_fee = 0), -- free pilot, not a hidden real charge
    confirmed_at timestamptz,
    confirmation_by timestamptz,
    previous_status text,
    check (from_city <> to_city)
);
create table public.freight_private_details (
    request_id uuid primary key references public.freight_requests(id) on delete cascade,
    pickup_address text not null check (length(trim(pickup_address)) between 5 and 500),
    delivery_address text not null check (length(trim(delivery_address)) between 5 and 500),
    contact text not null check (length(trim(contact)) between 5 and 200),
    instructions text not null check (length(instructions) <= 2000),
    operation_hash text not null
);
create table public.freight_bids (
    id uuid primary key,
    request_id uuid not null references public.freight_requests(id) on delete cascade,
    carrier_id uuid not null, -- historical actor ID: preserved when a completed-trip carrier deletes their account
    amount integer not null check (amount between 1 and 100000000),
    terms text not null check (length(trim(terms)) between 10 and 2000),
    valid_until timestamptz not null,
    created_at timestamptz not null default now(),
    request_version integer not null,
    status text not null default 'submitted' check (status in ('submitted','selected','confirmed','withdrawn','rejected')),
    vehicle_snapshot jsonb not null,
    unique (request_id, carrier_id)
);
alter table public.freight_requests add constraint freight_selected_bid_fk foreign key (selected_bid_id) references public.freight_bids(id) on delete set null;
create table public.freight_events (
    id uuid primary key default gen_random_uuid(),
    request_id uuid not null references public.freight_requests(id) on delete cascade,
    actor_id uuid not null, -- immutable audit identity, not a live account dependency
    status text not null,
    note text not null check (length(note) <= 2000),
    evidence_path text,
    created_at timestamptz not null default now()
);
create table public.freight_operations (
    id uuid primary key,
    actor_id uuid not null,
    request_id uuid not null references public.freight_requests(id) on delete cascade,
    action_hash text not null
);
create table public.freight_reviews (
    id uuid primary key default gen_random_uuid(),
    request_id uuid not null unique references public.freight_requests(id) on delete cascade,
    client_id uuid not null references public.profiles(id) on delete cascade,
    carrier_id uuid not null, -- historical actor ID: preserved when a completed-trip carrier deletes their account
    rating integer not null check (rating between 1 and 5),
    comment text not null check (length(comment) <= 2000)
);
create index freight_client_created on public.freight_requests(client_id,created_at desc,id);
create index freight_board on public.freight_requests(status,bid_deadline,created_at desc,id);
create index freight_carrier_dates on public.freight_requests(carrier_id,pickup_at,delivery_by);
create index freight_bid_request on public.freight_bids(request_id,created_at,id);
create index freight_event_request on public.freight_events(request_id,created_at,id);

create function public.freight_member(p_request uuid) returns boolean
language sql stable security definer set search_path = public as $$
    select exists(select 1 from public.freight_requests r where r.id=p_request
      and (r.client_id=auth.uid() or r.carrier_id=auth.uid() or public.is_admin()));
$$;
create function public.freight_request_owner(p_request uuid) returns boolean
language sql stable security definer set search_path = public as $$
    select exists(select 1 from public.freight_requests where id=p_request and client_id=auth.uid()) or public.is_admin();
$$;

alter table public.freight_vehicles enable row level security;
alter table public.freight_requests enable row level security;
alter table public.freight_private_details enable row level security;
alter table public.freight_bids enable row level security;
alter table public.freight_events enable row level security;
alter table public.freight_operations enable row level security;
alter table public.freight_reviews enable row level security;
create policy freight_vehicle_read on public.freight_vehicles for select to authenticated using (carrier_id=auth.uid() or public.is_admin());
create policy freight_request_read on public.freight_requests for select to authenticated using (
    client_id=auth.uid() or carrier_id=auth.uid() or public.is_admin()
    or (status='published' and public.is_driver() and public.is_verified_driver(auth.uid()))
);
create policy freight_private_read on public.freight_private_details for select to authenticated using (public.freight_member(request_id));
create policy freight_bid_read on public.freight_bids for select to authenticated using (carrier_id=auth.uid() or public.freight_request_owner(request_id));
create policy freight_event_read on public.freight_events for select to authenticated using (public.freight_member(request_id));
create policy freight_review_read on public.freight_reviews for select to authenticated using (public.freight_member(request_id));
-- No client-facing mutation policies, even for admins. Operations is internal-only.
revoke all on public.freight_operations from anon, authenticated;
grant select on public.freight_vehicles, public.freight_requests, public.freight_private_details,
    public.freight_bids, public.freight_events, public.freight_reviews to authenticated;
revoke insert,update,delete on public.freight_vehicles, public.freight_requests, public.freight_private_details,
    public.freight_bids, public.freight_events, public.freight_reviews from anon, authenticated;

create function public.freight_save_vehicle(p_vehicle jsonb) returns void
language plpgsql security definer set search_path=public as $$
begin
    if not public.is_driver() then raise exception 'Только перевозчик может сохранить машину'; end if;
    perform 1 from public.freight_vehicles where carrier_id=auth.uid() for update;
    if exists(select 1 from public.freight_requests where carrier_id=auth.uid() and status not in ('published','closed','cancelled')) then
      raise exception 'Сначала завершите или согласованно отмените назначенные рейсы. Машину нельзя подменить'; end if;
    if not exists(select 1 from public.vehicles where driver_id=auth.uid() and upper(trim(plate_number))=upper(trim(p_vehicle->>'plate'))) then
      raise exception 'Госномер должен совпадать с машиной в документах водителя'; end if;
    insert into public.freight_vehicles(carrier_id,plate,payload_kg,length_m,width_m,height_m,door_width_m,door_height_m,body,loading) values (
      auth.uid(),upper(trim(p_vehicle->>'plate')),(p_vehicle->>'payload_kg')::numeric,
      (p_vehicle->>'length_m')::numeric,(p_vehicle->>'width_m')::numeric,(p_vehicle->>'height_m')::numeric,
      (p_vehicle->>'door_width_m')::numeric,(p_vehicle->>'door_height_m')::numeric,p_vehicle->>'body',p_vehicle->>'loading'
    ) on conflict(carrier_id) do update set plate=excluded.plate,payload_kg=excluded.payload_kg,
      length_m=excluded.length_m,width_m=excluded.width_m,height_m=excluded.height_m,
      door_width_m=excluded.door_width_m,door_height_m=excluded.door_height_m,body=excluded.body,loading=excluded.loading,verified=false;
end;
$$;

create function public.freight_verify_vehicle(p_carrier uuid,p_approved boolean,p_snapshot jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare v public.freight_vehicles;
begin
    if not public.is_admin() then raise exception 'Проверка доступна администратору'; end if;
    select * into v from public.freight_vehicles where carrier_id=p_carrier for update;
    if v.carrier_id is null or to_jsonb(v) is distinct from p_snapshot then raise exception 'Параметры машины изменились. Обновите их перед проверкой'; end if;
    if p_approved and not public.is_verified_driver(p_carrier) then raise exception 'Сначала подтвердите действующие документы водителя'; end if;
    update public.freight_vehicles set verified=p_approved where carrier_id=p_carrier;
    if not found then raise exception 'Машина не найдена'; end if;
end;
$$;

-- Whole cargo manifest is immutable after publication. No hidden conversion of a changed load into an old bid.
create function public.freight_cargo_weight(p_items jsonb) returns numeric
language plpgsql immutable set search_path=public as $$
declare x jsonb; w numeric:=0; n integer; a numeric; b numeric; c numeric; kg numeric;
begin
    if p_items is null or jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items) not between 1 and 20 then
        raise exception 'Добавьте от 1 до 20 типов грузовых мест';
    end if;
    for x in select value from jsonb_array_elements(p_items) loop
        if jsonb_typeof(x->'id') is distinct from 'string' or jsonb_typeof(x->'name') is distinct from 'string'
          or jsonb_typeof(x->'count') is distinct from 'number' or jsonb_typeof(x->'weightKg') is distinct from 'number'
          or jsonb_typeof(x->'lengthM') is distinct from 'number' or jsonb_typeof(x->'widthM') is distinct from 'number'
          or jsonb_typeof(x->'heightM') is distinct from 'number' then raise exception 'Неверная структура грузового места'; end if;
        perform (x->>'id')::uuid;
        n:=(x->>'count')::integer; kg:=(x->>'weightKg')::numeric;
        a:=(x->>'lengthM')::numeric; b:=(x->>'widthM')::numeric; c:=(x->>'heightM')::numeric;
        if n is null or kg is null or a is null or b is null or c is null
          or n not between 1 and 1000 or kg<=0 or kg>10000 or a<=0 or a>20 or b<=0 or b>5 or c<=0 or c>5
          or length(trim(coalesce(x->>'name',''))) not between 1 and 120
          or jsonb_typeof(x->'stackable') is distinct from 'boolean' then raise exception 'Неверные масса или размеры грузового места'; end if;
        w:=w+kg*n;
    end loop;
    if (select count(distinct value->>'id') from jsonb_array_elements(p_items)) <> jsonb_array_length(p_items) then
      raise exception 'Идентификаторы грузовых мест должны различаться'; end if;
    if w<=0 or w>10000 then raise exception 'Вес с упаковкой должен быть не более 10 тонн'; end if;
    return w;
end;
$$;

create function public.freight_publish(p_id uuid,p_payload jsonb) returns uuid
language plpgsql security definer set search_path=public as $$
declare w numeric; old_owner uuid; h text:=md5(p_payload::text); stored_hash text;
begin
    if not exists(select 1 from public.profiles where id=auth.uid() and user_type='client') then raise exception 'Публикация доступна заказчику'; end if;
    -- Same operation ID serializes retries, including response loss after commit.
    perform pg_advisory_xact_lock(hashtextextended(p_id::text,0));
    select r.client_id,d.operation_hash into old_owner,stored_hash from public.freight_requests r join public.freight_private_details d on d.request_id=r.id where r.id=p_id;
    if found then
        if old_owner<>auth.uid() or stored_hash<>h then raise exception 'Идентификатор уже использован для другой заявки'; end if;
        return p_id;
    end if;
    w:=public.freight_cargo_weight(p_payload->'items');
    if (p_payload->>'from_city') not in ('Алматы','Астана','Шымкент','Караганда','Актобе','Атырау','Актау','Павлодар','Костанай','Семей','Усть-Каменогорск','Тараз','Кызылорда','Петропавловск','Кокшетау','Талдыкорган','Уральск')
      or (p_payload->>'to_city') not in ('Алматы','Астана','Шымкент','Караганда','Актобе','Атырау','Актау','Павлодар','Костанай','Семей','Усть-Каменогорск','Тараз','Кызылорда','Петропавловск','Кокшетау','Талдыкорган','Уральск') then raise exception 'Выберите город Казахстана из списка'; end if;
    if (p_payload->>'pickup_at')::timestamptz<=now() or (p_payload->>'bid_deadline')::timestamptz<=now()
      or (p_payload->>'delivery_by')::timestamptz>now()+interval '1 year' then raise exception 'Проверьте сроки подачи, торгов и доставки'; end if;
    insert into public.freight_requests(id,client_id,title,from_city,to_city,vehicle_class,body,loading,items,weight_kg,pickup_at,delivery_by,bid_deadline)
    values(p_id,auth.uid(),trim(p_payload->>'title'),trim(p_payload->>'from_city'),trim(p_payload->>'to_city'),
      (p_payload->>'vehicle_class')::integer,p_payload->>'body',p_payload->>'loading',p_payload->'items',w,
      (p_payload->>'pickup_at')::timestamptz,(p_payload->>'delivery_by')::timestamptz,(p_payload->>'bid_deadline')::timestamptz);
    insert into public.freight_private_details values(p_id,trim(p_payload->>'pickup_address'),trim(p_payload->>'delivery_address'),trim(p_payload->>'contact'),coalesce(p_payload->>'instructions',''),h);
    insert into public.freight_events(request_id,actor_id,status,note) values(p_id,auth.uid(),'published','Заявка опубликована. Ожидаются предложения, подача машины ещё не подтверждена.');
    return p_id;
end;
$$;

create function public.freight_vehicle_fits(p_request uuid,p_carrier uuid) returns boolean
language plpgsql stable security definer set search_path=public as $$
declare r public.freight_requests; v public.freight_vehicles; x jsonb; a numeric; b numeric; c numeric; vol numeric:=0; footprint numeric:=0;
begin
    select * into r from public.freight_requests where id=p_request;
    select * into v from public.freight_vehicles where carrier_id=p_carrier;
    if r.id is null or v.carrier_id is null or not v.verified or r.weight_kg>v.payload_kg or r.body<>v.body or r.loading<>v.loading then return false; end if;
    for x in select value from jsonb_array_elements(r.items) loop
        a:=(x->>'lengthM')::numeric; b:=(x->>'widthM')::numeric; c:=(x->>'heightM')::numeric;
        if not ((a<=v.length_m and b<=v.width_m) or (b<=v.length_m and a<=v.width_m)) or c>v.height_m then return false; end if;
        if v.loading='rear' and (least(a,b)>v.door_width_m or c>v.door_height_m) then return false; end if;
        vol:=vol+a*b*c*(x->>'count')::integer;
        if not (x->>'stackable')::boolean then footprint:=footprint+a*b*(x->>'count')::integer; end if;
    end loop;
    return vol<=v.length_m*v.width_m*v.height_m and footprint<=v.length_m*v.width_m;
end;
$$;

create function public.freight_submit_bid(p_id uuid,p_request uuid,p_amount integer,p_terms text,p_valid_until timestamptz,p_layout_confirmed boolean) returns uuid
language plpgsql security definer set search_path=public as $$
declare r public.freight_requests; v public.freight_vehicles; b public.freight_bids;
begin
    if not public.is_driver() or not public.is_verified_driver(auth.uid()) then raise exception 'Нужны действующие документы, подтверждённые администратором'; end if;
    select * into r from public.freight_requests where id=p_request for update;
    if r.id is null or r.status<>'published' or r.bid_deadline<=now() or r.pickup_at<=now() then raise exception 'Приём предложений закрыт'; end if;
    select * into v from public.freight_vehicles where carrier_id=auth.uid() for update;
    if p_layout_confirmed is distinct from true or not public.freight_vehicle_fits(p_request,auth.uid()) then raise exception 'Машина не подходит. Проверьте грузоподъёмность, размеры, погрузку и укладку'; end if;
    if p_valid_until<=now() or p_valid_until>r.pickup_at then raise exception 'Срок предложения должен истечь не позже подачи'; end if;
    select * into b from public.freight_bids where id=p_id;
    if found then
        if b.carrier_id<>auth.uid() or b.request_id<>p_request or b.amount<>p_amount or b.terms<>trim(p_terms) or b.valid_until<>p_valid_until then raise exception 'Повтор запроса содержит другие условия'; end if;
        return p_id;
    end if;
    if exists(select 1 from public.freight_bids where request_id=p_request and carrier_id=auth.uid() and status<>'withdrawn') then raise exception 'Предложение уже отправлено. Сначала отзовите его'; end if;
    -- Withdrawn rows are replaced in-place with a new operation ID; no selected bid can be edited.
    delete from public.freight_bids where request_id=p_request and carrier_id=auth.uid() and status='withdrawn';
    insert into public.freight_bids(id,request_id,carrier_id,amount,terms,valid_until,request_version,vehicle_snapshot)
    values(p_id,p_request,auth.uid(),p_amount,trim(p_terms),p_valid_until,r.version,to_jsonb(v));
    return p_id;
end;
$$;

create function public.freight_withdraw_bid(p_bid uuid) returns void
language plpgsql security definer set search_path=public as $$
declare req uuid; r public.freight_requests;
begin
    select request_id into req from public.freight_bids where id=p_bid and carrier_id=auth.uid();
    select * into r from public.freight_requests where id=req for update;
    if r.id is null then raise exception 'Предложение не найдено'; end if;
    if r.status<>'published' then raise exception 'Рейс уже выбран. Используйте отказ от рейса'; end if;
    update public.freight_bids set status='withdrawn' where id=p_bid and status in ('submitted','withdrawn');
end;
$$;

create function public.freight_choose_bid(p_request uuid,p_bid uuid,p_version integer) returns void
language plpgsql security definer set search_path=public as $$
declare r public.freight_requests; b public.freight_bids; v public.freight_vehicles;
begin
    select * into r from public.freight_requests where id=p_request for update;
    if r.id is null or r.client_id is distinct from auth.uid() then raise exception 'Выбор доступен владельцу заявки'; end if;
    if r.selected_bid_id=p_bid and r.status in ('awaiting_confirmation','agreed','arrived','loaded','in_transit','unloaded','documents_ready','closed') then return; end if;
    if r.status<>'published' or r.bid_deadline<=now() or r.version<>p_version then raise exception 'Заявка изменилась или приём предложений закрыт'; end if;
    select * into b from public.freight_bids where id=p_bid and request_id=p_request and status='submitted';
    if b.id is null or b.valid_until<=now() or b.request_version<>r.version then raise exception 'Предложение отозвано, устарело или истекло'; end if;
    select * into v from public.freight_vehicles where carrier_id=b.carrier_id for update;
    if not public.is_verified_driver(b.carrier_id) or not public.freight_vehicle_fits(p_request,b.carrier_id)
       or to_jsonb(v)<>b.vehicle_snapshot then raise exception 'Данные машины или документы изменились. Получите новое предложение'; end if;
    -- Serialize awards for a single vehicle across different requests; check after acquiring its lock.
    if exists(select 1 from public.freight_requests other where other.id<>r.id and other.carrier_id=b.carrier_id
      and other.status not in ('closed','cancelled','published') and tstzrange(other.pickup_at,other.delivery_by,'[)') && tstzrange(r.pickup_at,r.delivery_by,'[)')) then
      raise exception 'Машина уже назначена на пересекающийся рейс';
    end if;
    update public.freight_requests set selected_bid_id=b.id,carrier_id=b.carrier_id,agreed_price=b.amount,
      confirmation_by=least(b.valid_until,now()+interval '24 hours'),status='awaiting_confirmation' where id=p_request;
    update public.freight_bids set status=case when id=b.id then 'selected' else 'rejected' end where request_id=p_request and status='submitted';
    insert into public.freight_events(request_id,actor_id,status,note) values(p_request,auth.uid(),'awaiting_confirmation','Условия выбраны заказчиком. Требуется подтверждение перевозчика. Сервисный сбор пилота: 0 ₸.');
end;
$$;

create function public.freight_confirm(p_request uuid) returns void
language plpgsql security definer set search_path=public as $$
declare r public.freight_requests; b public.freight_bids; v public.freight_vehicles;
begin
    select * into r from public.freight_requests where id=p_request for update;
    if r.id is null or r.carrier_id is distinct from auth.uid() then raise exception 'Подтвердить должен выбранный перевозчик'; end if;
    if r.confirmed_at is not null and r.status<>'cancelled' then return; end if;
    if r.status<>'awaiting_confirmation' or r.confirmation_by<=now() or r.pickup_at<=now() then raise exception 'Срок подтверждения истёк. Свяжитесь с заказчиком'; end if;
    select * into b from public.freight_bids where id=r.selected_bid_id;
    select * into v from public.freight_vehicles where carrier_id=auth.uid() for update;
    if not public.is_verified_driver(auth.uid()) or to_jsonb(v)<>b.vehicle_snapshot or not public.freight_vehicle_fits(r.id,auth.uid()) then raise exception 'Проверьте машину и подтверждённые документы'; end if;
    update public.freight_requests set status='agreed',confirmed_at=now() where id=p_request;
    update public.freight_bids set status='confirmed' where id=r.selected_bid_id;
    insert into public.freight_events(request_id,actor_id,status,note) values(p_request,auth.uid(),'agreed','Перевозчик подтвердил машину и согласованную полную цену. Погрузка ещё не выполнена.');
end;
$$;

create function public.freight_transition(p_operation uuid,p_request uuid,p_expected text,p_target text,p_note text,p_evidence text default null) returns void
language plpgsql security definer set search_path=public as $$
declare r public.freight_requests; op public.freight_operations; h text; driver_action boolean:=false;
begin
    select * into r from public.freight_requests where id=p_request for update;
    if r.id is null or not public.freight_member(p_request) then raise exception 'Нет доступа к рейсу'; end if;
    h:=md5(jsonb_build_array(p_request,p_expected,p_target,p_note,p_evidence)::text);
    select * into op from public.freight_operations where id=p_operation;
    if found then
        if op.actor_id<>auth.uid() or op.request_id<>p_request or op.action_hash<>h then raise exception 'Операция уже использована'; end if;
        return;
    end if;
    if r.status is distinct from p_expected then raise exception 'Статус изменился. Обновите рейс перед действием'; end if;
    if length(trim(coalesce(p_note,''))) not between 3 and 2000 then raise exception 'Добавьте пояснение к действию'; end if;
    if p_target='cancelled' then
        if r.status not in ('published','awaiting_confirmation','agreed','arrived') then raise exception 'Груз уже принят. Откройте инцидент'; end if;
        if not (r.client_id=auth.uid() or r.carrier_id=auth.uid() or public.is_admin()) then raise exception 'Нет доступа'; end if;
    elsif p_target='dispute' then
        if r.status in ('published','cancelled','closed','dispute') then raise exception 'Инцидент недоступен в этом статусе'; end if;
    elsif r.status='dispute' then
        if not public.is_admin() or p_target is distinct from r.previous_status then raise exception 'Только администратор может вернуть рейс в предыдущий статус с пояснением'; end if;
    elsif p_target='closed' then
        if r.status<>'documents_ready' or r.client_id<>auth.uid() then raise exception 'Закрыть рейс после документов должен заказчик'; end if;
    else
        driver_action:=true;
        if r.carrier_id<>auth.uid() or r.confirmed_at is null then raise exception 'Нужен выбранный перевозчик'; end if;
        if r.status in ('agreed','arrived') and not public.is_verified_driver(auth.uid()) then raise exception 'Перед приёмом груза нужны действующие подтверждённые документы'; end if;
        if not ((r.status='agreed' and p_target='arrived') or (r.status='arrived' and p_target='loaded')
          or (r.status='loaded' and p_target='in_transit') or (r.status='in_transit' and p_target='unloaded')
          or (r.status='unloaded' and p_target='documents_ready')) then raise exception 'Недопустимый переход рейса'; end if;
    end if;
    if driver_action and p_target in ('loaded','unloaded','documents_ready') then
        if p_evidence is null or split_part(p_evidence,'/',1)<>p_request::text or split_part(p_evidence,'/',2)<>auth.uid()::text
          or not exists(select 1 from storage.objects where bucket_id='freight-evidence' and name=p_evidence and (metadata->>'size')::bigint between 1 and 10485760)
          then raise exception 'Прикрепите файл подтверждения (PDF или изображение, до 10 МБ)'; end if;
        if exists(select 1 from public.freight_events where request_id=p_request and evidence_path=p_evidence) then raise exception 'Для этого этапа нужен отдельный файл подтверждения'; end if;
    end if;
    update public.freight_requests set status=p_target,previous_status=case when p_target='dispute' then r.status else previous_status end where id=p_request;
    insert into public.freight_events(request_id,actor_id,status,note,evidence_path) values(p_request,auth.uid(),p_target,trim(p_note),p_evidence);
    insert into public.freight_operations values(p_operation,auth.uid(),p_request,h);
end;
$$;

create function public.freight_review(p_request uuid,p_rating integer,p_comment text) returns void
language plpgsql security definer set search_path=public as $$
declare r public.freight_requests; reviewed_carrier uuid;
begin
    select * into r from public.freight_requests where id=p_request for update;
    if r.id is null or r.client_id is distinct from auth.uid() or r.status<>'closed' then raise exception 'Отзыв доступен заказчику завершённого рейса'; end if;
    if exists(select 1 from public.freight_reviews where request_id=p_request) then return; end if;
    select coalesce(r.carrier_id,b.carrier_id) into reviewed_carrier from public.freight_bids b where b.id=r.selected_bid_id and b.request_id=r.id;
    if reviewed_carrier is null then raise exception 'Не найден перевозчик завершённого рейса. Обратитесь к оператору'; end if;
    insert into public.freight_reviews(request_id,client_id,carrier_id,rating,comment) values(p_request,auth.uid(),reviewed_carrier,p_rating,trim(p_comment));
end;
$$;

-- RPCs have explicit caller checks; internal fit/weight helpers must not disclose other requests.
do $$ declare f record; begin
  for f in select p.oid::regprocedure as signature,p.proname from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname like 'freight_%' loop
    execute format('revoke all on function %s from public,anon,authenticated',f.signature);
    if f.proname not in ('freight_cargo_weight','freight_vehicle_fits') then execute format('grant execute on function %s to authenticated',f.signature); end if;
  end loop;
end $$;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('freight-evidence','freight-evidence',false,10485760,array['application/pdf','image/jpeg','image/png'])
on conflict(id) do update set public=false,file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;
create policy freight_evidence_read on storage.objects for select to authenticated using (
    bucket_id='freight-evidence' and public.freight_member((storage.foldername(name))[1]::uuid)
);
create policy freight_evidence_insert on storage.objects for insert to authenticated with check (
    bucket_id='freight-evidence' and public.freight_member((storage.foldername(name))[1]::uuid)
    and (storage.foldername(name))[2]=auth.uid()::text
);
-- Append-only evidence: no client UPDATE/DELETE policies; stage events keep durable file paths, never expiring URLs.

-- Retire creation through the old client path. Historical amounts cannot be rewritten by a driver.
drop policy if exists orders_insert_client on public.orders;
drop policy if exists orders_select on public.orders;
create policy orders_select on public.orders for select to authenticated using(client_id=auth.uid() or driver_id=auth.uid() or public.is_admin());
revoke execute on function public.accept_order(uuid) from public,anon,authenticated;
create function public.guard_legacy_order_money() returns trigger language plpgsql set search_path=public as $$
begin
    if (new.price,new.driver_earning,new.client_id,new.weight,new.tariff_type) is distinct from
       (old.price,old.driver_earning,old.client_id,old.weight,old.tariff_type) then raise exception 'Исторические условия заказа неизменяемы'; end if;
    return new;
end;
$$;
create trigger guard_legacy_money before update on public.orders for each row execute function public.guard_legacy_order_money();

-- Driver identity scans are not a public image gallery. Existing stored URLs are resolved into signed URLs by the app.
update storage.buckets set public=false where id='driver-documents';
drop policy if exists driver_docs_read on storage.objects;
create policy driver_docs_read on storage.objects for select to authenticated using (
    bucket_id='driver-documents' and ((storage.foldername(name))[1]=auth.uid()::text or public.is_admin())
);
create function public.freight_invalidate_vehicle_documents() returns trigger language plpgsql security definer set search_path=public as $$
begin
    if (old.plate_number,old.model,old.capacity) is distinct from (new.plate_number,new.model,new.capacity) then
      if exists(select 1 from public.freight_requests where carrier_id=new.driver_id and status not in ('published','closed','cancelled')) then
        raise exception 'Нельзя менять машину во время назначенного рейса'; end if;
      update public.driver_documents set is_verified=false,verification_status='pending' where driver_id=new.driver_id and document_type='vehicleRegistration';
      update public.freight_vehicles set verified=false where carrier_id=new.driver_id;
    end if;
    return new;
end;
$$;
revoke all on function public.freight_invalidate_vehicle_documents() from public,anon,authenticated;
create trigger freight_identity_change after update on public.vehicles for each row execute function public.freight_invalidate_vehicle_documents();

-- Preserve the existing account-deletion feature without losing an active shipment mid-trip.
-- Completed carrier trips keep their bid/vehicle snapshot and audit IDs; private access still requires a live participant account.
create function public.freight_guard_account_deletion() returns trigger language plpgsql security definer set search_path=public as $$
begin
    if exists(select 1 from public.freight_requests where (client_id=old.id or carrier_id=old.id) and status not in ('closed','cancelled')) then
      raise exception 'Перед удалением аккаунта завершите или отмените активные заявки. Для принятого груза обратитесь к оператору'; end if;
    return old;
end;
$$;
revoke all on function public.freight_guard_account_deletion() from public,anon,authenticated;
create trigger freight_account_deletion before delete on auth.users for each row execute function public.freight_guard_account_deletion();

commit;
