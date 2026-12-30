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

type CapacitorGlobal = { isNativePlatform?: () => boolean; isPluginAvailable?: (name: string) => boolean };
/** The Android / iPhone app (Capacitor) with the native Bluetooth plugin built in. The app's WebView has no Web
 * Bluetooth, so the plugin does the radio work instead. Older app builds without the plugin answer false. */
export const canUseNativeBle = () => {
  const cap = (globalThis as { Capacitor?: CapacitorGlobal }).Capacitor;
  return !!cap?.isNativePlatform?.() && (cap.isPluginAvailable?.("BluetoothLe") ?? false);
};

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

/** The slice of @capacitor-community/bluetooth-le's BleClient this app uses (tests pass a fake). */
export interface NativeBle {
  initialize(o?: { androidNeverForLocation?: boolean }): Promise<void>;
  isEnabled(): Promise<boolean>;
  requestDevice(o: { services?: string[]; optionalServices?: string[]; namePrefix?: string }): Promise<{ deviceId: string; name?: string }>;
  connect(deviceId: string, onDisconnect?: (deviceId: string) => void): Promise<void>;
  getMtu?(deviceId: string): Promise<number>;
  startNotifications(deviceId: string, service: string, characteristic: string, cb: (v: DataView) => void): Promise<void>;
  write(deviceId: string, service: string, characteristic: string, v: DataView): Promise<void>;
  disconnect(deviceId: string): Promise<void>;
}

/** Bluetooth LE inside the Android / iPhone app, through the native plugin. Same service, characteristics,
 * framing and 180-byte chunks as Web Bluetooth, so the chamber can't tell the two apart. */
export async function openNativeBluetooth(ble?: NativeBle): Promise<Link> {
  // loaded only inside the app, so the website never downloads it
  const client: NativeBle = ble ?? (await import("@capacitor-community/bluetooth-le")).BleClient;
  // Android 12+: asks for "Nearby devices" only, and tells Android the scan is never used for location
  await client.initialize({ androidNeverForLocation: true });
  if (!(await client.isEnabled())) throw new Error("Bluetooth is turned off. Turn it on in your phone's settings, then try again.");
  const dev = await client.requestDevice({ services: [BLE.service], optionalServices: [BLE.service] });
  const lineFns: Array<(l: string) => void> = [];
  const closeFns: Array<() => void> = [];
  let open = true;
  const ended = () => {
    if (!open) return;
    open = false;
    closeFns.forEach((f) => f());
  };
  await client.connect(dev.deviceId, ended);
  // the plugin asks for a large MTU on Android; if the phone settles on a small one, send smaller pieces
  let size: number = BLE.chunk;
  try {
    const mtu = await client.getMtu?.(dev.deviceId);
    if (mtu && mtu - 3 < size) size = Math.max(20, mtu - 3);
  } catch {
    /* not reported on this platform: keep 180 */
  }
  const framer = new LineFramer();
  const dec = new TextDecoder();
  await client.startNotifications(dev.deviceId, BLE.service, BLE.tx, (v) => {
    for (const l of framer.push(dec.decode(v, { stream: true }))) lineFns.forEach((f) => f(l));
  });
  const enc = new TextEncoder();
  let queue = Promise.resolve();
  return {
    kind: "ble",
    label: `Bluetooth (${dev.name ?? "chamber"})`,
    // one write at a time, each confirmed by the chamber, so pieces never arrive out of order
    send: (l) => (queue = queue.then(async () => {
      for (const part of chunk(l, size)) {
        const b = enc.encode(part);
        await client.write(dev.deviceId, BLE.service, BLE.rx, new DataView(b.buffer, b.byteOffset, b.byteLength));
      }
    })),
    onLine: (f) => lineFns.push(f),
    onClose: (f) => closeFns.push(f),
    close: async () => {
      await client.disconnect(dev.deviceId).catch(() => {});
      ended();
    },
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
