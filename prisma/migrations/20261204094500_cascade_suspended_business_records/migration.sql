-- Check tenant-local references after the statement so tenant cascades can remove both rows.

ALTER TABLE "dine_menu_items" DROP CONSTRAINT "dine_menu_items_category_id_fkey",
  ADD CONSTRAINT "dine_menu_items_category_id_fkey" FOREIGN KEY ("category_id") REFERENCES "dine_menu_categories"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "dine_order_items" DROP CONSTRAINT "dine_order_items_menu_item_id_fkey",
  ADD CONSTRAINT "dine_order_items_menu_item_id_fkey" FOREIGN KEY ("menu_item_id") REFERENCES "dine_menu_items"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "dine_purchases" DROP CONSTRAINT "dine_purchases_supplier_id_fkey",
  ADD CONSTRAINT "dine_purchases_supplier_id_fkey" FOREIGN KEY ("supplier_id") REFERENCES "dine_suppliers"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "dine_purchase_items" DROP CONSTRAINT "dine_purchase_items_stock_item_id_fkey",
  ADD CONSTRAINT "dine_purchase_items_stock_item_id_fkey" FOREIGN KEY ("stock_item_id") REFERENCES "dine_stock_items"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "stay_rooms" DROP CONSTRAINT "stay_rooms_room_type_id_fkey",
  ADD CONSTRAINT "stay_rooms_room_type_id_fkey" FOREIGN KEY ("room_type_id") REFERENCES "stay_room_types"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "stay_reservations" DROP CONSTRAINT "stay_reservations_guest_id_fkey",
  ADD CONSTRAINT "stay_reservations_guest_id_fkey" FOREIGN KEY ("guest_id") REFERENCES "stay_guests"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "stay_reservations" DROP CONSTRAINT "stay_reservations_room_type_id_fkey",
  ADD CONSTRAINT "stay_reservations_room_type_id_fkey" FOREIGN KEY ("room_type_id") REFERENCES "stay_room_types"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "bill_sale_items" DROP CONSTRAINT "bill_sale_items_product_id_fkey",
  ADD CONSTRAINT "bill_sale_items_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "bill_products"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "bill_purchase_items" DROP CONSTRAINT "bill_purchase_items_product_id_fkey",
  ADD CONSTRAINT "bill_purchase_items_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "bill_products"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "supplier_purchases" DROP CONSTRAINT "supplier_purchases_supplier_id_fkey",
  ADD CONSTRAINT "supplier_purchases_supplier_id_fkey" FOREIGN KEY ("supplier_id") REFERENCES "dine_suppliers"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "supplier_payments" DROP CONSTRAINT "supplier_payments_supplier_id_fkey",
  ADD CONSTRAINT "supplier_payments_supplier_id_fkey" FOREIGN KEY ("supplier_id") REFERENCES "dine_suppliers"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "supplier_credit_adjustments" DROP CONSTRAINT "supplier_credit_adjustments_supplier_id_fkey",
  ADD CONSTRAINT "supplier_credit_adjustments_supplier_id_fkey" FOREIGN KEY ("supplier_id") REFERENCES "dine_suppliers"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "supplier_payment_allocations" DROP CONSTRAINT "supplier_payment_allocations_supplier_id_fkey",
  ADD CONSTRAINT "supplier_payment_allocations_supplier_id_fkey" FOREIGN KEY ("supplier_id") REFERENCES "dine_suppliers"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "supplier_payment_allocations" DROP CONSTRAINT "supplier_payment_allocations_purchase_id_fkey",
  ADD CONSTRAINT "supplier_payment_allocations_purchase_id_fkey" FOREIGN KEY ("purchase_id") REFERENCES "supplier_purchases"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

ALTER TABLE "supplier_ledger_entries" DROP CONSTRAINT "supplier_ledger_entries_supplier_id_fkey",
  ADD CONSTRAINT "supplier_ledger_entries_supplier_id_fkey" FOREIGN KEY ("supplier_id") REFERENCES "dine_suppliers"("id") ON DELETE NO ACTION ON UPDATE CASCADE;

CREATE OR REPLACE FUNCTION saf_payables_guard() RETURNS trigger
  LANGUAGE plpgsql AS
$$
DECLARE
  o jsonb;
  n jsonb;
  k text;
  allowed text[];
BEGIN
  -- The originating tenant row has already been removed by the same statement.
  IF (pg_trigger_depth() > 1 AND NOT EXISTS (SELECT 1 FROM public.tenants WHERE id = OLD.tenant_id))
     OR coalesce(current_setting('app.audit_purge', true), '') = 'on' THEN
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
  END IF;
  IF TG_OP = 'DELETE' OR TG_TABLE_NAME IN ('supplier_ledger_entries', 'supplier_purchase_items') THEN
    RAISE EXCEPTION 'SAF_PAYABLES_IMMUTABLE: % rows cannot be %d', TG_TABLE_NAME, lower(TG_OP) USING ERRCODE = '42501';
  END IF;
  o := to_jsonb(OLD);
  n := to_jsonb(NEW);
  allowed := CASE TG_TABLE_NAME
    WHEN 'supplier_purchases' THEN ARRAY['status', 'cancelled_at', 'cancelled_by_id', 'cancel_reason', 'invoice_no', 'due_date', 'notes', 'attachment_key', 'updated_at']
    WHEN 'supplier_payments' THEN ARRAY['status', 'reversed_at', 'reversed_by_id', 'reverse_reason', 'reference', 'notes', 'receipt_key', 'updated_at', 'source_purchase_id']
    WHEN 'supplier_credit_adjustments' THEN ARRAY['status', 'reversed_at', 'reversed_by_id', 'reverse_reason', 'updated_at', 'purchase_id']
    WHEN 'supplier_payment_allocations' THEN ARRAY['voided_at', 'void_reason']
  END;
  FOR k IN SELECT jsonb_object_keys(n) LOOP
    IF (o -> k) IS DISTINCT FROM (n -> k) AND NOT (k = ANY (allowed)) THEN
      RAISE EXCEPTION 'SAF_PAYABLES_IMMUTABLE: %.% cannot be changed; record a reversal or adjustment instead', TG_TABLE_NAME, k USING ERRCODE = '42501';
    END IF;
  END LOOP;
  -- One-way status changes.
  IF (o ->> 'status') IN ('CANCELLED', 'REVERSED') AND (o -> 'status') IS DISTINCT FROM (n -> 'status') THEN
    RAISE EXCEPTION 'SAF_PAYABLES_IMMUTABLE: a cancelled or reversed record cannot be reopened' USING ERRCODE = '42501';
  END IF;
  IF TG_TABLE_NAME = 'supplier_payment_allocations' AND (o ->> 'voided_at') IS NOT NULL
     AND ((o -> 'voided_at') IS DISTINCT FROM (n -> 'voided_at') OR (o -> 'void_reason') IS DISTINCT FROM (n -> 'void_reason')) THEN
    RAISE EXCEPTION 'SAF_PAYABLES_IMMUTABLE: a voided allocation cannot be changed' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END
$$;
