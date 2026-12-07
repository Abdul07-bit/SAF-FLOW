import { describe, expect, it } from "vitest";
import { todayIST } from "@/lib/dates";
import { api, createBusiness } from "../helpers";

describe("Personal shifts and one-time POS items", () => {
  it("uses an employee's personal shift for manual attendance", async () => {
    const { manager } = await createBusiness([{ productCode: "bill", tier: "GROWTH" }]);
    const employee = await api("POST", "/bill/staff/employees", {
      cookie: manager,
      body: {
        fullName: "Night Cashier", designation: "Cashier", shiftStart: "22:00", shiftEnd: "06:00",
        emergencyContact: "9800012345", emergencyContactName: "Meera", emergencyContactRelationship: "Sister",
      },
    });
    expect(employee.status, JSON.stringify(employee.body)).toBe(201);
    const edit = await api("PATCH", `/bill/staff/employees/${employee.body.id}`, {
      cookie: manager, body: { emergencyContactRelationship: "Spouse" },
    });
    expect(edit.status).toBe(200);
    const employees = await api("GET", "/bill/staff/employees", { cookie: manager });
    expect(employees.body.items).toContainEqual(expect.objectContaining({
      id: employee.body.id, emergencyContact: "9800012345",
      emergencyContactName: "Meera", emergencyContactRelationship: "Spouse",
    }));
    const date = todayIST();
    const attendance = await api("POST", "/bill/staff/attendance/mark", {
      cookie: manager,
      body: { employeeId: employee.body.id, date, status: "LATE", checkIn: "22:15", checkOut: "06:00" },
    });
    expect(attendance.status, JSON.stringify(attendance.body)).toBe(200);
    expect(attendance.body).toMatchObject({ workedMinutes: 465, lateMinutes: 15, source: "MANAGER" });
    const sheet = await api("GET", `/bill/staff/attendance?date=${date}`, { cookie: manager });
    expect(sheet.body.rows).toContainEqual(expect.objectContaining({
      shift: expect.objectContaining({ startTime: "22:00", endTime: "06:00" }),
      record: expect.objectContaining({ id: attendance.body.id }),
    }));
  });

  it("bills a one-time service and removes its loyalty point on void", async () => {
    const { manager } = await createBusiness([{ productCode: "bill", tier: "GROWTH" }]);
    const customer = await api("POST", "/bill/customers", {
      cookie: manager,
      body: {
        name: "Anu", phone: "9800011111", entryDate: "2026-12-01",
        place: "Kochi", purchaseHistory: "Bought a phone case before joining the billing system.",
      },
    });
    expect(customer.status, JSON.stringify(customer.body)).toBe(201);
    const edit = await api("PATCH", `/bill/customers/${customer.body.id}`, {
      cookie: manager, body: { place: "Ernakulam" },
    });
    expect(edit.status).toBe(200);
    const sale = await api("POST", "/bill/sales", {
      cookie: manager,
      body: {
        items: [{ name: "Gift wrapping", unitPrice: 2500, qty: 2 }],
        customer: { name: "Anu", phone: "9800011111", whatsappOffers: true },
        paymentMethod: "CASH",
      },
    });
    expect(sale.status, JSON.stringify(sale.body)).toBe(201);
    expect(sale.body).toMatchObject({ total: 5000, items: [{ name: "Gift wrapping", productId: null }] });
    const historyPath = `/bill/customers/${sale.body.customer.id}/history`;
    const history = await api("GET", historyPath, { cookie: manager });
    expect(history.body).toMatchObject({
      customer: {
        id: customer.body.id, place: "Ernakulam", entryDate: "2026-12-01T00:00:00.000Z",
        purchaseHistory: "Bought a phone case before joining the billing system.",
      },
      loyaltyPoints: 1, promotionUrl: expect.stringContaining("https://wa.me/"),
    });
    const voided = await api("POST", `/bill/sales/${sale.body.id}/void`, { cookie: manager, body: { reason: "Billing correction" } });
    expect(voided.status, JSON.stringify(voided.body)).toBe(200);
    expect((await api("GET", historyPath, { cookie: manager })).body.loyaltyPoints).toBe(0);
  });

  it("includes a one-time Dine POS item in the order total", async () => {
    const { manager } = await createBusiness([{ productCode: "dine", tier: "GROWTH" }]);
    const order = await api("POST", "/dine/orders", {
      cookie: manager,
      body: { source: "POS", type: "TAKEAWAY", items: [{ name: "Daily special", unitPrice: 12500, qty: 2 }] },
    });
    expect(order.status, JSON.stringify(order.body)).toBe(201);
    expect(order.body).toMatchObject({ total: 25000, items: [{ menuItemId: null, name: "Daily special" }] });
    const settled = await api("POST", `/dine/orders/${order.body.id}/settle`, { cookie: manager, body: { paymentMethod: "CASH" } });
    expect(settled.status, JSON.stringify(settled.body)).toBe(200);
    expect(settled.body.order).toMatchObject({ status: "PAID", total: 25000 });
  });
});
