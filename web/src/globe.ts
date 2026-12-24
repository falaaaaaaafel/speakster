import { AmbientLight, CanvasTexture, DirectionalLight, Group, LatheGeometry, Mesh, MeshLambertMaterial, MeshPhongMaterial, PerspectiveCamera, Quaternion, Scene, SphereGeometry, SRGBColorSpace, TorusGeometry, Vector2, Vector3 } from "three";
import { feature } from "topojson-client";
import land from "world-atlas/land-110m.json";
import { load, moving } from "./art.js";
import { Theatre, tint } from "./paper.js";

const PLACES: Record<string, [lon: number, lat: number]> = {
  french: [4.84, 45.76], english: [-73.99, 40.69], german: [13.4, 52.52], arabic: [35.5, 33.89], mandarin: [116.4, 39.94],
};
const HOME: [number, number] = [106.8, -6.2];

/** Point on the unit sphere. The seam of the texture lies at the date line. */
const point = ([lon, lat]: [number, number], r = 1) => {
  const [a, b] = [((lon + 180) * Math.PI) / 180, (lat * Math.PI) / 180];
  return new Vector3(-Math.cos(a) * Math.cos(b) * r, Math.sin(b) * r, Math.sin(a) * Math.cos(b) * r);
};

export interface Globe {
  /** Turns to the city, comes closer, and resolves when it is there. */
  travel(language: string): Promise<void>;
  face(language: string): void;
  close(): void;
}

/** An old painted globe on a brass ring. `pins` are the buttons of the five cities. */
export async function openGlobe(host: HTMLElement, pins: Map<string, HTMLElement>): Promise<Globe> {
  const [ship, whale, wind] = await Promise.all(["world-ship", "world-whale", "world-wind"].map(load)) as [HTMLImageElement, HTMLImageElement, HTMLImageElement];
  const scene = new Scene();
  const camera = new PerspectiveCamera(30, 1, 0.1, 30);
  scene.add(new AmbientLight(tint("#ffe9cc"), 1.7));
  const sun = new DirectionalLight(tint("#fff0d6"), 2.2);
  sun.position.set(-3, 3, 5);
  scene.add(sun);

  const ball = new Group();
  ball.add(new Mesh(new SphereGeometry(1, 72, 48), new MeshLambertMaterial({ map: chart([ship, whale, wind]) })));
  for (const [name, at] of [...Object.entries(PLACES), ["home", HOME] as const]) {
    const knob = new Mesh(new SphereGeometry(name === "home" ? 0.016 : 0.024, 16, 12), new MeshPhongMaterial({ color: name === "home" ? "#1f3f86" : "#c8331f", shininess: 60 }));
    knob.position.copy(point(at, 1.01));
    ball.add(knob);
  }
  scene.add(ball);
  const brass = new MeshPhongMaterial({ color: "#b98a34", shininess: 90, specular: "#ffe7a8" });
  // A brass meridian around the silhouette, on a turned foot, so that nothing hides the map.
  const ring = new Mesh(new TorusGeometry(1.1, 0.03, 16, 120), brass);
  const foot = new Mesh(new LatheGeometry([[0, -1.13], [0.05, -1.14], [0.09, -1.18], [0.05, -1.23], [0.1, -1.27], [0.34, -1.33], [0.36, -1.36], [0, -1.36]].map(([x, y]) => new Vector2(x, y)), 48), brass);
  for (const y of [1.1, -1.1]) {
    const cap = new Mesh(new SphereGeometry(0.055, 24, 16), brass);
    cap.position.y = y;
    scene.add(cap);
  }
  scene.add(ring, foot);

  const goal = new Quaternion();
  /** Rotation that brings a place to the middle, slightly below the eye. */
  const facing = (at: [number, number]) => {
    const [lon, lat] = at;
    const spin = new Quaternion().setFromAxisAngle(new Vector3(0, 1, 0), Math.PI / 2 - ((lon + 180) * Math.PI) / 180);
    const tilt = new Quaternion().setFromAxisAngle(new Vector3(1, 0, 0), ((lat - 14) * Math.PI) / 180);
    return tilt.multiply(spin);
  };
  let far = 5.2;
  let near = 1;
  let want = 1;
  let held = false;
  let idle = 0;
  let there: (() => void) | null = null;
  goal.copy(facing([62, 30]));
  ball.quaternion.copy(goal);

  const at = new Map([...pins.keys()].map((l) => [l, new Vector3()]));
  const theatre = new Theatre(host, scene, camera, (seconds, now) => {
    const speed = moving() ? 1 - Math.exp(-seconds * 4.2) : 1;
    if (!held && !there && moving() && now - idle > 5) goal.premultiply(new Quaternion().setFromAxisAngle(new Vector3(0, 1, 0), seconds * 0.05));
    ball.quaternion.slerp(goal, speed);
    near += (want - near) * speed;
    camera.position.set(0, 0.2 * near, far * near);
    camera.lookAt(0, -0.12 * near, 0);
    for (const [name, p] of at) p.copy(point(PLACES[name]!, 1.02)).applyQuaternion(ball.quaternion);
    if (there && Math.abs(near - want) < 0.03) {
      there();
      there = null;
    }
    return moving() || there !== null;
  }, (w, h) => {
    const half = Math.tan(Math.PI / 12);
    far = 1.3 / Math.min(half, half * (w / h)) + 0.4;
  });
  theatre.shows = (p) => p.z > 0.3;
  for (const [name, el] of pins) theatre.pins.set(name, { el, at: at.get(name)! });

  const canvas = theatre.renderer.domElement;
  canvas.style.touchAction = "pan-y";
  canvas.addEventListener("pointerdown", (e) => {
    held = true;
    canvas.setPointerCapture(e.pointerId);
  });
  canvas.addEventListener("pointermove", (e) => {
    if (!held) return;
    idle = performance.now() / 1000;
    const turn = (axis: Vector3, by: number) => goal.premultiply(new Quaternion().setFromAxisAngle(axis, by));
    turn(new Vector3(0, 1, 0), e.movementX * 0.007);
    if (e.pointerType === "mouse") turn(new Vector3(1, 0, 0), e.movementY * 0.005);
    theatre.wake();
  });
  for (const end of ["pointerup", "pointercancel"]) canvas.addEventListener(end, () => (held = false));

  const face = (language: string) => {
    idle = performance.now() / 1000;
    goal.copy(facing(PLACES[language]!));
    theatre.wake();
  };
  return {
    face,
    travel(language) {
      face(language);
      want = 0.42;
      return new Promise((resolve) => {
        there = resolve;
        theatre.wake();
      });
    },
    close: () => theatre.close(),
  };
}

type Ring = [number, number][];

/** Draws the world like an old engraved chart: parchment land, blue sea, fine lines. */
function chart([ship, whale, wind]: [HTMLImageElement, HTMLImageElement, HTMLImageElement]): CanvasTexture {
  const [W, H] = [2048, 1024];
  const c = Object.assign(document.createElement("canvas"), { width: W, height: H });
  const g = c.getContext("2d")!;
  const sea = g.createLinearGradient(0, 0, 0, H);
  for (const [stop, color] of [[0, "#d8cfa9"], [0.16, "#7fa3a8"], [0.5, "#3f7795"], [0.84, "#7fa3a8"], [1, "#d8cfa9"]] as const) sea.addColorStop(stop, color);
  g.fillStyle = sea;
  g.fillRect(0, 0, W, H);
  const xy = ([lon, lat]: [number, number]) => [((lon + 180) / 360) * W, ((90 - lat) / 180) * H] as const;
  g.strokeStyle = "rgb(250 236 200 / .28)";
  g.lineWidth = 1.2;
  g.beginPath();
  for (let lon = -180; lon <= 180; lon += 15) { g.moveTo(...xy([lon, 85])); g.lineTo(...xy([lon, -85])); }
  for (let lat = -75; lat <= 75; lat += 15) { g.moveTo(...xy([-180, lat])); g.lineTo(...xy([180, lat])); }
  g.stroke();
  const shapes = feature(land as never, (land as never as { objects: { land: never } }).objects.land) as unknown as { features: { geometry: { coordinates: Ring[][] } }[] };
  const coast = new Path2D();
  for (const { geometry } of shapes.features) for (const polygon of geometry.coordinates) for (const ring of polygon) {
    ring.forEach((p, i) => (i ? coast.lineTo(...xy(p)) : coast.moveTo(...xy(p))));
    coast.closePath();
  }
  // Rings along the shore, the way engravers drew shallow water.
  for (const [width, color] of [[17, "rgb(240 224 180 / .22)"], [10, "rgb(240 224 180 / .3)"], [4, "#5d3b1c"]] as const) {
    g.lineWidth = width;
    g.strokeStyle = color;
    g.stroke(coast);
  }
  const earth = g.createLinearGradient(0, 0, 0, H);
  for (const [stop, color] of [[0, "#f3ead2"], [0.25, "#d9c27f"], [0.45, "#e2b765"], [0.6, "#b7b565"], [0.8, "#dcc386"], [1, "#f3ead2"]] as const) earth.addColorStop(stop, color);
  g.fillStyle = earth;
  g.fill(coast, "evenodd");
  g.save();
  g.clip(coast, "evenodd");
  g.strokeStyle = "rgb(110 72 30 / .16)";
  g.lineWidth = 1;
  g.beginPath();
  for (let i = -H; i < W; i += 7) { g.moveTo(i, 0); g.lineTo(i + H, H); }
  g.stroke();
  g.restore();
  const put = (image: HTMLImageElement, at: [number, number], size: number) => {
    const [x, y] = xy(at);
    const tall = (size * image.naturalHeight) / image.naturalWidth;
    g.drawImage(image, x - size / 2, y - tall / 2, size, tall);
  };
  put(ship, [-38, 28], 104);
  put(ship, [84, -22], 92);
  put(whale, [-28, -28], 120);
  put(whale, [160, 22], 104);
  put(wind, [-128, -8], 104);
  const texture = new CanvasTexture(c);
  texture.colorSpace = SRGBColorSpace;
  texture.anisotropy = 8;
  return texture;
}
