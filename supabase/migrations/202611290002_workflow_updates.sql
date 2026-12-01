-- Workflow updates:
-- 1. All authenticated drivers can view published freight requests on the driver board.
-- 2. Every freight request receives a unique KZ######### track_number.
-- 3. Manual schedule fields (bid_deadline, pickup_at, delivery_by) are defaulted server-side.
-- 4. Bidding strictly requires an admin-confirmed vehicle and valid driver credentials.
begin;

-- 1. Unique track_number generator and column on freight_requests
create or replace function public.generate_freight_track_number()
returns text
language plpgsql
volatile
security definer
set search_path = public
as $$
declare
    candidate text;
begin
    loop
        candidate := 'KZ' || lpad(floor(random() * 1000000000)::bigint::text, 9, '0');
        exit when not exists (select 1 from public.freight_requests where track_number = candidate)
              and not exists (select 1 from public.orders where track_number = candidate);
    end loop;
    return candidate;
end;
$$;
revoke all on function public.generate_freight_track_number() from public, anon, authenticated;

alter table public.freight_requests add column if not exists track_number text;

update public.freight_requests
set track_number = public.generate_freight_track_number()
where track_number is null;

alter table public.freight_requests
    alter column track_number set default public.generate_freight_track_number(),
    alter column track_number set not null;

create unique index if not exists idx_freight_requests_track_number
    on public.freight_requests (track_number);

-- 2. Driver board visibility: all drivers see published requests; private addresses stay protected in freight_private_details
drop policy if exists freight_request_read on public.freight_requests;
create policy freight_request_read on public.freight_requests for select to authenticated using (
    client_id = auth.uid()
    or carrier_id = auth.uid()
    or public.is_admin()
    or (status = 'published' and public.is_driver())
);

-- Enable Realtime notifications for freight_requests when running in Supabase
do $$
begin
    if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
       and not exists (
           select 1 from pg_publication_tables
           where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'freight_requests'
       ) then
        alter publication supabase_realtime add table public.freight_requests;
    end if;
end $$;

-- 3. Default schedule fields on publish so client form does not require manual dates
create or replace function public.freight_publish(p_id uuid, p_payload jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare
    w numeric;
    old_owner uuid;
    h text := md5(p_payload::text);
    stored_hash text;
    v_bid_deadline timestamptz;
    v_pickup_at timestamptz;
    v_delivery_by timestamptz;
begin
    if not exists (select 1 from public.profiles where id = auth.uid() and user_type = 'client') then
        raise exception 'Публикация доступна заказчику';
    end if;
    perform pg_advisory_xact_lock(hashtextextended(p_id::text, 0));
    select r.client_id, d.operation_hash into old_owner, stored_hash
    from public.freight_requests r
    join public.freight_private_details d on d.request_id = r.id
    where r.id = p_id;
    if found then
        if old_owner <> auth.uid() or stored_hash <> h then
            raise exception 'Идентификатор уже использован для другой заявки';
        end if;
        return p_id;
    end if;

    w := public.freight_cargo_weight(p_payload->'items');
    if (p_payload->>'from_city') not in ('Алматы','Астана','Шымкент','Караганда','Актобе','Атырау','Актау','Павлодар','Костанай','Семей','Усть-Каменогорск','Тараз','Кызылорда','Петропавловск','Кокшетау','Талдыкорган','Уральск')
      or (p_payload->>'to_city') not in ('Алматы','Астана','Шымкент','Караганда','Актобе','Атырау','Актау','Павлодар','Костанай','Семей','Усть-Каменогорск','Тараз','Кызылорда','Петропавловск','Кокшетау','Талдыкорган','Уральск') then
        raise exception 'Выберите город Казахстана из списка';
    end if;

    v_bid_deadline := coalesce(nullif(p_payload->>'bid_deadline', '')::timestamptz, now() + interval '30 days');
    v_pickup_at := coalesce(nullif(p_payload->>'pickup_at', '')::timestamptz, greatest(v_bid_deadline + interval '1 hour', now() + interval '30 days 1 hour'));
    v_delivery_by := coalesce(nullif(p_payload->>'delivery_by', '')::timestamptz, v_pickup_at + interval '1 day');

    if v_pickup_at <= now() or v_bid_deadline <= now() or v_delivery_by <= v_pickup_at or v_bid_deadline > v_pickup_at then
        v_bid_deadline := now() + interval '30 days';
        v_pickup_at := now() + interval '30 days 1 hour';
        v_delivery_by := now() + interval '31 days';
    end if;

    insert into public.freight_requests(
        id, client_id, title, from_city, to_city, vehicle_class, body, loading, items, weight_kg, pickup_at, delivery_by, bid_deadline
    ) values (
        p_id, auth.uid(), trim(p_payload->>'title'), trim(p_payload->>'from_city'), trim(p_payload->>'to_city'),
        (p_payload->>'vehicle_class')::integer, p_payload->>'body', p_payload->>'loading', p_payload->'items', w,
        v_pickup_at, v_delivery_by, v_bid_deadline
    );

    insert into public.freight_private_details
    values (p_id, trim(p_payload->>'pickup_address'), trim(p_payload->>'delivery_address'), trim(p_payload->>'contact'), coalesce(p_payload->>'instructions', ''), h);

    insert into public.freight_events(request_id, actor_id, status, note)
    values (p_id, auth.uid(), 'published', 'Заявка опубликована. Ожидаются предложения перевозчиков.');

    return p_id;
end;
$$;

-- 4. Require confirmed truck + valid credentials to take orders, without manual date-picker coupling
create or replace function public.guard_trip_coverage() returns trigger
language plpgsql security definer set search_path = public as $$
declare
    carrier uuid;
begin
    if tg_table_name = 'freight_bids' then
        carrier := new.carrier_id;
    else
        if new.status = old.status or new.status not in ('awaiting_confirmation', 'agreed', 'loaded') then
            return new;
        end if;
        carrier := new.carrier_id;
    end if;
    perform 1 from public.freight_vehicles where carrier_id = carrier for update;
    if not public.is_verified_driver(carrier) or not exists (
        select 1 from public.current_driver_credentials
        where driver_id = carrier
          and document_type = 'insurance'
          and (expiry_date at time zone 'Asia/Almaty')::date >= (now() at time zone 'Asia/Almaty')::date
    ) then
        raise exception 'Страховка должна покрывать весь рейс.';
    end if;
    return new;
end;
$$;

create or replace function public.freight_submit_bid(
    p_id uuid, p_request uuid, p_amount integer, p_terms text, p_valid_until timestamptz, p_layout_confirmed boolean
) returns uuid
language plpgsql security definer set search_path = public as $$
declare
    r public.freight_requests;
    v public.freight_vehicles;
    b public.freight_bids;
    v_until timestamptz;
begin
    if not public.is_driver() then
        raise exception 'Нужны действующие документы, подтверждённые администратором';
    end if;
    select * into v from public.freight_vehicles where carrier_id = auth.uid() for update;
    if v.carrier_id is null or not v.verified or not public.is_verified_driver(auth.uid()) then
        raise exception 'Подтвердите машину и документы в разделе «Мой транспорт», чтобы брать заказы';
    end if;
    select * into r from public.freight_requests where id = p_request for update;
    if r.id is null or r.status <> 'published' then
        raise exception 'Приём предложений закрыт';
    end if;
    if p_layout_confirmed is distinct from true or not public.freight_vehicle_fits(p_request, auth.uid()) then
        raise exception 'Машина не подходит. Проверьте грузоподъёмность, размеры, погрузку и укладку';
    end if;
    v_until := greatest(coalesce(p_valid_until, now() + interval '30 days'), now() + interval '7 days');

    select * into b from public.freight_bids where id = p_id;
    if found then
        if b.carrier_id <> auth.uid() or b.request_id <> p_request or b.amount <> p_amount or b.terms <> trim(p_terms) then
            raise exception 'Повтор запроса содержит другие условия';
        end if;
        return p_id;
    end if;
    if exists (select 1 from public.freight_bids where request_id = p_request and carrier_id = auth.uid() and status <> 'withdrawn') then
        raise exception 'Предложение уже отправлено. Сначала отзовите его';
    end if;
    delete from public.freight_bids where request_id = p_request and carrier_id = auth.uid() and status = 'withdrawn';
    insert into public.freight_bids(id, request_id, carrier_id, amount, terms, valid_until, request_version, vehicle_snapshot)
    values (p_id, p_request, auth.uid(), p_amount, trim(p_terms), v_until, r.version, to_jsonb(v));
    return p_id;
end;
$$;

create or replace function public.freight_choose_bid(p_request uuid, p_bid uuid, p_version integer) returns void
language plpgsql security definer set search_path = public as $$
declare
    r public.freight_requests;
    b public.freight_bids;
    v public.freight_vehicles;
begin
    select * into r from public.freight_requests where id = p_request for update;
    if r.id is null or r.client_id is distinct from auth.uid() then
        raise exception 'Выбор доступен владельцу заявки';
    end if;
    if r.selected_bid_id = p_bid and r.status in ('awaiting_confirmation','agreed','arrived','loaded','in_transit','unloaded','documents_ready','closed') then
        return;
    end if;
    if r.status <> 'published' or r.version <> p_version then
        raise exception 'Заявка изменилась или приём предложений закрыт';
    end if;
    select * into b from public.freight_bids where id = p_bid and request_id = p_request and status = 'submitted';
    if b.id is null or b.request_version <> r.version then
        raise exception 'Предложение отозвано, устарело или истекло';
    end if;
    select * into v from public.freight_vehicles where carrier_id = b.carrier_id for update;
    if not public.is_verified_driver(b.carrier_id) or not public.freight_vehicle_fits(p_request, b.carrier_id)
       or to_jsonb(v) <> b.vehicle_snapshot then
        raise exception 'Данные машины или документы изменились. Получите новое предложение';
    end if;
    update public.freight_requests
    set selected_bid_id = b.id,
        carrier_id = b.carrier_id,
        agreed_price = b.amount,
        confirmation_by = now() + interval '7 days',
        status = 'awaiting_confirmation'
    where id = p_request;
    update public.freight_bids
    set status = case when id = b.id then 'selected' else 'rejected' end
    where request_id = p_request and status = 'submitted';
    insert into public.freight_events(request_id, actor_id, status, note)
    values (p_request, auth.uid(), 'awaiting_confirmation', 'Условия выбраны заказчиком. Требуется подтверждение перевозчика. Сервисный сбор пилота: 0 ₸.');
end;
$$;

create or replace function public.freight_confirm(p_request uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
    r public.freight_requests;
    b public.freight_bids;
    v public.freight_vehicles;
begin
    select * into r from public.freight_requests where id = p_request for update;
    if r.id is null or r.carrier_id is distinct from auth.uid() then
        raise exception 'Подтвердить должен выбранный перевозчик';
    end if;
    if r.confirmed_at is not null and r.status <> 'cancelled' then
        return;
    end if;
    if r.status <> 'awaiting_confirmation' or (r.confirmation_by is not null and r.confirmation_by <= now()) then
        raise exception 'Срок подтверждения истёк. Свяжитесь с заказчиком';
    end if;
    select * into b from public.freight_bids where id = r.selected_bid_id;
    select * into v from public.freight_vehicles where carrier_id = auth.uid() for update;
    if not public.is_verified_driver(auth.uid()) or to_jsonb(v) <> b.vehicle_snapshot or not public.freight_vehicle_fits(r.id, auth.uid()) then
        raise exception 'Проверьте машину и подтверждённые документы';
    end if;
    update public.freight_requests set status = 'agreed', confirmed_at = now() where id = p_request;
    update public.freight_bids set status = 'confirmed' where id = r.selected_bid_id;
    insert into public.freight_events(request_id, actor_id, status, note)
    values (p_request, auth.uid(), 'agreed', 'Перевозчик подтвердил машину и согласованную полную цену. Погрузка ещё не выполнена.');
end;
$$;

revoke all on function public.freight_publish(uuid, jsonb), public.freight_submit_bid(uuid, uuid, integer, text, timestamptz, boolean),
    public.freight_choose_bid(uuid, uuid, integer), public.freight_confirm(uuid) from public, anon;
grant execute on function public.freight_publish(uuid, jsonb), public.freight_submit_bid(uuid, uuid, integer, text, timestamptz, boolean),
    public.freight_choose_bid(uuid, uuid, integer), public.freight_confirm(uuid) to authenticated;

commit;
