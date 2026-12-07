ALTER TABLE "employee_profiles"
  ADD COLUMN "emergency_contact_name" TEXT,
  ADD COLUMN "emergency_contact_relationship" TEXT;

ALTER TABLE "bill_customers"
  ADD COLUMN "place" TEXT,
  ADD COLUMN "entry_date" DATE,
  ADD COLUMN "purchase_history" TEXT;
