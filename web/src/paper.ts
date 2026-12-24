import {
  BufferAttribute, CanvasTexture, Color, DoubleSide, Group, LinearFilter, LinearMipmapLinearFilter, Mesh, MeshBasicMaterial, MeshLambertMaterial,
  type Object3D, type PerspectiveCamera, PlaneGeometry, type Scene, SRGBColorSpace, type Texture, Vector3, WebGLRenderer,
} from "three";
import { load, moving } from "./art.js";

/** A picture that was cut out of paper. The files carry a cream paper edge and are clear around it. */
export async function paper(name: string, sharp = 4): Promise<Texture> {
  return print(await load(name), sharp);
}

export function print(image: HTMLImageElement | HTMLCanvasElement, sharp = 4): Texture {
  // A canvas gives every browser the same alpha, and lets a large file shrink.
  const canvas = document.createElement("canvas");
  const [w, h] = image instanceof HTMLImageElement ? [image.naturalWidth, image.naturalHeight] : [image.width, image.height];
  canvas.width = w;
  canvas.height = h;
  canvas.getContext("2d")!.drawImage(image, 0, 0);
  const texture = new CanvasTexture(canvas);
  texture.colorSpace = SRGBColorSpace;
  texture.minFilter = LinearMipmapLinearFilter;
  texture.magFilter = LinearFilter;
  texture.anisotropy = sharp;
  return texture;
}

export const shapeOf = (t: Texture) => {
  const { width, height } = t.image as { width: number; height: number };
  return width / height;
};

const sheet = (map: Texture, lit: boolean, glow: number) => {
  const how = { map, alphaTest: 0.5, alphaToCoverage: true, side: DoubleSide };
  // A painting has its own light and shade, so only a part of it comes from the scene.
  return lit ? new MeshLambertMaterial({ ...how, emissive: "#fff", emissiveMap: map, emissiveIntensity: glow }) : new MeshBasicMaterial(how);
};

/** An upright card that stands on its lower edge, folded once in the middle like in a pop-up book. */
export function card(map: Texture, height: number, { fold = 0, layers = 2, lit = true, glow = 0.3 } = {}): Group {
  const width = height * shapeOf(map);
  const geometry = new PlaneGeometry(width, height, 2, 1);
  geometry.translate(0, height / 2, 0);
  const at = geometry.getAttribute("position") as BufferAttribute;
  for (let i = 0; i < at.count; i++) if (Math.abs(at.getX(i)) < 1e-4) at.setZ(i, fold * width);
  // The halves catch the light at different angles only when they do not share the fold.
  const flat = geometry.toNonIndexed();
  flat.computeVertexNormals();
  geometry.dispose();
  const group = new Group();
  const front = sheet(map, lit, glow);
  for (let i = 0; i < layers; i++) {
    const layer = new Mesh(flat, i ? (front.clone() as typeof front) : front);
    if (i) Object.assign(layer.material, { color: new Color("#e6d6b8"), emissiveIntensity: 0 });
    layer.position.z = -0.022 * i;
    layer.castShadow = i === 0;
    layer.receiveShadow = i === 0 && fold > 0;
    group.add(layer);
  }
  return group;
}

/** Soft round shadow for everything that walks, so the large shadows never have to be drawn again. */
let blot: CanvasTexture | undefined;
export function footprint(width: number): Mesh {
  if (!blot) {
    const c = Object.assign(document.createElement("canvas"), { width: 64, height: 64 });
    const g = c.getContext("2d")!;
    const fade = g.createRadialGradient(32, 32, 4, 32, 32, 31);
    fade.addColorStop(0, "rgb(40 24 10 / .55)");
    fade.addColorStop(1, "rgb(40 24 10 / 0)");
    g.fillStyle = fade;
    g.fillRect(0, 0, 64, 64);
    blot = new CanvasTexture(c);
  }
  const mesh = new Mesh(new PlaneGeometry(width, width * 0.55), new MeshBasicMaterial({ map: blot, transparent: true, depthWrite: false }));
  mesh.rotation.x = -Math.PI / 2;
  mesh.position.y = 0.012;
  mesh.renderOrder = 1;
  return mesh;
}

export function clear(root: Object3D): void {
  root.traverse((o) => {
    const { geometry, material } = o as Mesh;
    geometry?.dispose();
    for (const m of material ? [material].flat() : []) {
      (m as MeshBasicMaterial).map?.dispose();
      m.dispose();
    }
  });
  blot = undefined;
}

export interface Pin {
  el: HTMLElement;
  at: Vector3;
}

/** Shows a scene, thirty times a second at most, and only while someone can see it. */
export class Theatre {
  readonly renderer: WebGLRenderer;
  readonly pins = new Map<string, Pin>();
  private frame = 0;
  private last = 0;
  private slow = 0;
  private dirty = true;
  private readonly size: ResizeObserver;
  /** Hides pins, for example those behind the globe. */
  shows: (at: Vector3) => boolean = () => true;
  private readonly spot = new Vector3();

  constructor(
    readonly host: HTMLElement,
    readonly scene: Scene,
    readonly camera: PerspectiveCamera,
    /** Moves the scene. Returns whether it wants to be called again. */
    private readonly act: (seconds: number, now: number) => boolean,
    private readonly resized: (width: number, height: number) => void,
  ) {
    this.renderer = new WebGLRenderer({ antialias: true, alpha: true, powerPreference: "low-power" });
    const { domElement } = this.renderer;
    domElement.setAttribute("aria-hidden", "true");
    host.prepend(domElement);
    this.size = new ResizeObserver(() => this.fit());
    this.size.observe(host);
    domElement.addEventListener("webglcontextlost", () => host.dispatchEvent(new Event("lost")));
    document.addEventListener("visibilitychange", this.wake);
    this.fit();
  }

  private fit(): void {
    const { clientWidth: w, clientHeight: h } = this.host;
    if (!w || !h) return;
    this.renderer.setPixelRatio(Math.min(devicePixelRatio, [2, 1.5, 1, 1][this.slow]!));
    this.renderer.setSize(w, h);
    this.camera.aspect = w / h;
    this.resized(w, h);
    this.camera.updateProjectionMatrix();
    this.wake();
  }

  /** Something changed that has to be drawn. */
  readonly wake = (): void => {
    this.dirty = true;
    if (!this.frame && !document.hidden) this.frame = requestAnimationFrame(this.tick);
  };

  private readonly tick = (now: number): void => {
    this.frame = 0;
    if (!this.host.isConnected) return this.close();
    if (document.hidden) return;
    const gap = now - this.last;
    if (this.last && gap < 30) {
      this.frame = requestAnimationFrame(this.tick);
      return;
    }
    this.last = now;
    const again = this.act(Math.min(gap, 100) / 1000, now / 1000);
    if (again || this.dirty) {
      this.dirty = false;
      const began = performance.now();
      this.renderer.render(this.scene, this.camera);
      this.place();
      this.measure(performance.now() - began);
    }
    if (again && moving()) this.frame = requestAnimationFrame(this.tick);
    else if (again) this.frame = window.setTimeout(() => this.tick(performance.now()), 200);
  };

  /** Old phones get a coarser picture instead of a slow one. */
  private spent: number[] = [];
  private measure(ms: number): void {
    this.spent.push(ms);
    if (this.spent.length < 24) return;
    const middle = this.spent.sort((a, b) => a - b)[12]!;
    this.spent = [];
    if (middle < 24 || this.slow === 3) return;
    this.slow += 1;
    if (this.slow === 3) this.renderer.shadowMap.enabled = false;
    this.fit();
  }

  private place(): void {
    const { clientWidth: w, clientHeight: h } = this.host;
    for (const { el, at } of this.pins.values()) {
      const p = this.spot.copy(at).project(this.camera);
      const x = (p.x * 0.5 + 0.5) * w;
      const y = (0.5 - p.y * 0.5) * h;
      const seen = Math.abs(p.x) < 1.02 && Math.abs(p.y) < 1.02 && this.shows(at);
      el.style.transform = `translate(${x.toFixed(1)}px, ${y.toFixed(1)}px) translate(-50%, -50%)`;
      el.dataset.seen = String(seen);
    }
  }

  close(): void {
    cancelAnimationFrame(this.frame);
    this.size.disconnect();
    document.removeEventListener("visibilitychange", this.wake);
    clear(this.scene);
    this.renderer.dispose();
    this.renderer.domElement.remove();
  }
}

export const tint = (hex: string) => new Color(hex);
