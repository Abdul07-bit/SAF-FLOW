ALTER TABLE "employee_profiles"
  ADD COLUMN "shift_start" TEXT,
  ADD COLUMN "shift_end" TEXT;

ALTER TABLE "bill_customers"
  ADD COLUMN "whatsapp_offers" BOOLEAN NOT NULL DEFAULT false;

ALTER TABLE "bill_sale_items" ALTER COLUMN "product_id" DROP NOT NULL;
ALTER TABLE "dine_order_items" ALTER COLUMN "menu_item_id" DROP NOT NULL;
