import { BLE, chunk, LineFramer, SERIAL_BAUD } from "@clc/core-protocol";
import { SimChamber } from "./simChamber";

/** A byte pipe to the chamber that carries one JSON message per line. */
export interface Link {
  kind: "serial" | "ble" | "sim";
  label: string;
  send(line: string): Promise<void>;
  onLine(fn: (line: string) => void): void;
  onClose(fn: () => void): void;
  close(): Promise<void>;
}

type SerialPortLike = {
  open(o: { baudRate: number }): Promise<void>;
  close(): Promise<void>;
  readable: ReadableStream<Uint8Array> | null;
  writable: WritableStream<Uint8Array> | null;
  getInfo?(): { usbVendorId?: number; usbProductId?: number };
};

export const canUseSerial = () => typeof navigator !== "undefined" && "serial" in navigator;
export const canUseBluetooth = () => typeof navigator !== "undefined" && "bluetooth" in navigator;

/** USB serial (Web Serial: Chrome and Edge on computers, recent Chrome on Android). */
export async function openSerial(): Promise<Link> {
  const serial = (navigator as unknown as { serial: { requestPort(): Promise<SerialPortLike> } }).serial;
  const port = await serial.requestPort();
  await port.open({ baudRate: SERIAL_BAUD });
  const framer = new LineFramer();
  const lineFns: Array<(l: string) => void> = [];
  const closeFns: Array<() => void> = [];
  const enc = new TextEncoder();
  const writer = port.writable!.getWriter();
  const reader = port.readable!.getReader();
  let open = true;
  (async () => {
    const dec = new TextDecoder();
    try {
      for (;;) {
        const { value, done } = await reader.read();
        if (done) break;
        for (const l of framer.push(dec.decode(value, { stream: true }))) lineFns.forEach((f) => f(l));
      }
    } catch {
      /* unplugged */
    }
    if (open) { open = false; closeFns.forEach((f) => f()); }
  })();
  return {
    kind: "serial",
    label: "USB serial",
    send: async (l) => { await writer.write(enc.encode(l)); },
    onLine: (f) => lineFns.push(f),
    onClose: (f) => closeFns.push(f),
    close: async () => {
      open = false;
      try { await reader.cancel(); } catch { /* already closed */ }
      reader.releaseLock();
      writer.releaseLock();
      await port.close().catch(() => {});
    },
  };
}

type BleChar = {
  writeValueWithoutResponse?(v: BufferSource): Promise<void>;
  writeValue(v: BufferSource): Promise<void>;
  startNotifications(): Promise<BleChar>;
  addEventListener(t: string, f: (e: Event) => void): void;
  value?: DataView;
};

/** Bluetooth LE (Web Bluetooth: Chrome on Android and computers; not iPhone browsers). */
export async function openBluetooth(): Promise<Link> {
  const bt = (navigator as unknown as { bluetooth: { requestDevice(o: unknown): Promise<{ name?: string; gatt: { connect(): Promise<{ getPrimaryService(u: string): Promise<{ getCharacteristic(u: string): Promise<BleChar> }>; disconnect(): void }> }; addEventListener(t: string, f: () => void): void }> } }).bluetooth;
  const dev = await bt.requestDevice({ filters: [{ services: [BLE.service] }, { namePrefix: BLE.namePrefix }], optionalServices: [BLE.service] });
  const server = await dev.gatt.connect();
  const svc = await server.getPrimaryService(BLE.service);
  const rx = await svc.getCharacteristic(BLE.rx);
  const tx = await svc.getCharacteristic(BLE.tx);
  const framer = new LineFramer();
  const lineFns: Array<(l: string) => void> = [];
  const closeFns: Array<() => void> = [];
  const dec = new TextDecoder();
  await tx.startNotifications();
  tx.addEventListener("characteristicvaluechanged", (e) => {
    const v = (e.target as unknown as BleChar).value!;
    for (const l of framer.push(dec.decode(v))) lineFns.forEach((f) => f(l));
  });
  dev.addEventListener("gattserverdisconnected", () => closeFns.forEach((f) => f()));
  const enc = new TextEncoder();
  let queue = Promise.resolve();
  return {
    kind: "ble",
    label: `Bluetooth (${dev.name ?? "chamber"})`,
    // writes are serialized: GATT allows one operation at a time
    send: (l) => (queue = queue.then(async () => {
      for (const part of chunk(l)) {
        const b = enc.encode(part);
        if (rx.writeValueWithoutResponse) await rx.writeValueWithoutResponse(b);
        else await rx.writeValue(b);
      }
    })),
    onLine: (f) => lineFns.push(f),
    onClose: (f) => closeFns.push(f),
    close: async () => server.disconnect(),
  };
}

/** The simulated chamber, running in the page. */
export function openSim(): Link & { sim: SimChamber } {
  const sim = new SimChamber(24);
  const lineFns: Array<(l: string) => void> = [];
  const closeFns: Array<() => void> = [];
  const emit = (objs: object[]) => objs.forEach((o) => setTimeout(() => lineFns.forEach((f) => f(JSON.stringify(o))), 5));
  const timer = setInterval(() => emit(sim.tick(performance.now())), 50);
  return {
    kind: "sim",
    label: "Simulated chamber",
    sim,
    send: async (l) => { emit(sim.handle(l.trim(), performance.now())); },
    onLine: (f) => lineFns.push(f),
    onClose: (f) => closeFns.push(f),
    close: async () => { clearInterval(timer); closeFns.forEach((f) => f()); },
  };
}
