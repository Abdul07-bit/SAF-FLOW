"use client";

import { useState } from "react";
import { Button, Card, Field, Input } from "@/components/ui";
import { rupeesToPaise } from "@/lib/money";

export function CustomPosItem({ onAdd }: { onAdd: (name: string, unitPrice: number) => void }) {
  const [name, setName] = useState("");
  const [price, setPrice] = useState("");

  return (
    <Card title="One-time item or service">
      <form className="flex flex-wrap items-end gap-2" onSubmit={(event) => {
        event.preventDefault();
        if (!name.trim() || price === "") return;
        onAdd(name.trim(), rupeesToPaise(price));
        setName("");
        setPrice("");
      }}>
        <Field label="Name" required><Input value={name} maxLength={100} onChange={(event) => setName(event.target.value)} required /></Field>
        <Field label="Price (Rs)" required><Input type="number" min="0" max="1000000" step="0.01" value={price} onChange={(event) => setPrice(event.target.value)} required /></Field>
        <Button type="submit">Add to bill</Button>
      </form>
    </Card>
  );
}
