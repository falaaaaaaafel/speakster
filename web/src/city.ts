import {
  AmbientLight, BufferAttribute, BufferGeometry, CanvasTexture, CylinderGeometry, DirectionalLight, DoubleSide, type Group, Mesh, MeshBasicMaterial,
  MeshLambertMaterial, type Object3D, PCFShadowMap, PerspectiveCamera, PlaneGeometry, PointLight, Points, PointsMaterial, Raycaster, RepeatWrapping,
  Scene, SRGBColorSpace, type Texture, Vector2, Vector3,
} from "three";
import { MapControls } from "three/addons/controls/MapControls.js";
import { load, moving } from "./art.js";
import { card, footprint, paper, print, shapeOf, Theatre, tint } from "./paper.js";
import { type Light, NIGHT, type SpotId, WORLDS } from "./worlds.js";

/** Half the width and half the depth of the page that the city stands on. */
const WIDE = 4.6;
const DEEP = 7.6;
type Place = [x: number, z: number];

const SPOTS: Record<SpotId, Place> = { a: [-2.5, 4.3], b: [-2.5, 1.75], c: [2.5, 1.75], d: [-2.5, -0.9], exam: [2.5, -0.9], shop: [2.6, 4.3] };
const HEIGHTS: Record<SpotId, number> = { a: 2.3, b: 2.3, c: 2.1, d: 2.55, exam: 2.45, shop: 2.2 };
const SIGHTS: Record<"sight-1" | "sight-2", Place> = { "sight-1": [-2.3, -4.7], "sight-2": [2.3, -4.7] };
const START: Place = [0, 5.1];
const MAILBOX: Place = [0.95, 3.35];
const SECRETS: Place[] = [[-0.9, 0.35], [0.95, -1.55]];

/** Everything a tap can reach has a pin, and every pin has a button in the page. */
export type PinId = SpotId | "sight-1" | "sight-2" | "secret-1" | "secret-2" | "mail" | "persona";

export interface City {
  /** Sends the traveller there and resolves on arrival. */
  walk(to: PinId): Promise<void>;
  look(at: PinId): void;
  zoom(factor: number): void;
  turn(): void;
  close(): void;
}

interface Options {
  language: string;
  /** Buttons that follow their place on the map. */
  pins: Map<PinId, HTMLElement>;
  /** Pictures of the two secrets. */
  secrets: string[];
  /** Where the persona waits. */
  next: SpotId | null;
  from: PinId | null;
  traveller: HTMLCanvasElement;
  night: boolean;
  /** The book opens only the first time. */
  fresh: boolean;
  /** Pixels hidden behind other things on each side. */
  covered(): { top: number; bottom: number; left: number };
  pick(id: PinId): void;
}

const smooth = (t: number) => 1 - (1 - t) ** 3;
/** Overshoots a little, like paper that springs up. */
const spring = (t: number) => 1 + 2.2 * (t - 1) ** 3 + 1.2 * (t - 1) ** 2;
const between = (a: number, b: number) => a + Math.random() * (b - a);

export async function openCity(host: HTMLElement, o: Options): Promise<City> {
  const world = WORLDS[o.language]!;
  const { language } = o;
  const picture = (name: string, sharp?: number) => paper(`${language}-${name}`, sharp);
  const names = ["a", "b", "c", "d", "exam", "shop", "sight-1", "sight-2", "row", "tree", "lamp", "mailbox", "ride", "animal", "person-1", "person-2", "person-3", "walk", ...o.secrets.map((s) => `thing-${s}`)];
  const [maps, back, grass, stone, water, clouds] = await Promise.all([
    Promise.all(names.map(async (n) => [n, await picture(n)] as const)).then((all) => new Map(all)),
    load(`${language}-back`), load(`ground-${world.ground}`), load("ground-road"), load("ground-water"),
    Promise.all([paper("world-cloud-1"), paper("world-cloud-2")]),
  ]);
  const map = (name: string) => maps.get(name)!;

  const scene = new Scene();
  const camera = new PerspectiveCamera(30, 1, 1, 120);
  const light: Light = o.night ? { ...NIGHT } : world.light;
  const glow = o.night ? 0.1 : 0.32;
  scene.add(new AmbientLight(tint(light.shade), light.ambient));
  const sun = new DirectionalLight(tint(light.sun), light.strength);
  sun.position.set(-6, 9, 9);
  sun.castShadow = true;
  sun.shadow.mapSize.set(1536, 1536);
  Object.assign(sun.shadow.camera, { left: -9, right: 9, top: 10, bottom: -9, near: 1, far: 40 });
  sun.shadow.bias = -0.004;
  sun.shadow.normalBias = 0.03;
  scene.add(sun);

  // The open book: cover, a block of pages and the painted page on top.
  const box = (w: number, h: number, d: number, y: number, color: string) => {
    const mesh = new Mesh(new PlaneGeometry(w, d), new MeshLambertMaterial({ color: tint(color) }));
    mesh.rotation.x = -Math.PI / 2;
    mesh.position.y = y;
    mesh.receiveShadow = true;
    scene.add(mesh);
    const front = new Mesh(new PlaneGeometry(w, h), new MeshLambertMaterial({ color: tint(color) }));
    front.position.set(0, y - h / 2, d / 2);
    scene.add(front);
  };
  box(WIDE * 2 + 0.7, 0.2, DEEP * 2 + 0.7, -0.42, "#6b2a22");
  for (let i = 0; i < 6; i++) box(WIDE * 2 + 0.16 - i * 0.02, 0.07, DEEP * 2 + 0.16 - i * 0.02, -0.38 + i * 0.07, i % 2 ? "#efe0bf" : "#dcc99f");
  const page = new Mesh(new PlaneGeometry(WIDE * 2, DEEP * 2), new MeshLambertMaterial({ map: drawPage(world, grass, stone) }));
  page.rotation.x = -Math.PI / 2;
  page.receiveShadow = true;
  scene.add(page);

  let flow: Texture | undefined;
  if (world.water) {
    const [far, near] = world.water;
    flow = tiled(water, 0.42);
    flow.repeat.set(3, (3 * (near - far)) / (WIDE * 2));
    const river = new Mesh(new PlaneGeometry(WIDE * 2 - 0.36, near - far), new MeshLambertMaterial({ map: flow }));
    river.rotation.x = -Math.PI / 2;
    river.position.set(0, 0.012, (far + near) / 2);
    river.receiveShadow = true;
    scene.add(river);
    if (world.bridge) scene.add(bridge(far, near));
  }

  /** Cards that spring up when the book opens, from the back to the front. */
  const cards: { group: Group; at: number }[] = [];
  const pick: Object3D[] = [];
  const stand = (name: string, height: number, [x, z]: Place, more: { fold?: number; id?: PinId; flip?: boolean; layers?: number } = {}) => {
    const group = card(map(name), height, { fold: more.fold ?? 0, layers: more.layers ?? 3, glow });
    group.position.set(x, 0.01, z);
    if (more.flip) group.scale.x = -1;
    if (more.id) {
      group.userData.id = more.id;
      pick.push(group);
    }
    scene.add(group);
    cards.push({ group, at: (z + DEEP) / (DEEP * 2) });
    return group;
  };

  const spotAt = { ...SPOTS, ...SIGHTS, ...world.moved } as Record<SpotId | "sight-1" | "sight-2", Place>;
  for (const id of Object.keys(SPOTS) as SpotId[]) {
    // A tall house and a wide stall both keep to their own piece of land.
    const height = Math.min(HEIGHTS[id], 2.85 / shapeOf(map(id)));
    stand(id, height, spotAt[id], { fold: 0.09, id });
  }
  world.sights.forEach((height, i) => {
    const id = i ? "sight-2" : "sight-1";
    stand(id, Math.min(height, 4.2 / shapeOf(map(id))), spotAt[id], { fold: 0.05, id });
  });
  stand("row", (WIDE * 2 - 0.5) / shapeOf(map("row")), [0, -DEEP + 0.75], { layers: 2 });

  const trees = ([[-4.05, 3.1], [4.1, 3.05], [-4.05, 0.45], [4.1, 0.4], [-0.85, -1.6], [-4, -2.0]] as Place[])
    .filter(([, z]) => !world.water || z < world.water[0] - 0.2 || z > world.water[1] + 0.2)
    .map((at, i) => stand("tree", 1.35 + (i % 3) * 0.16, at, { fold: 0.06, flip: i % 2 === 1, layers: 2 }));
  const lamps = ([[-0.85, 4.55], [0.9, 2.05], [-0.85, 1.55], [0.85, -0.35]] as Place[]).map((at) => stand("lamp", 1.05, at, { layers: 2 }));
  if (o.night || language === "mandarin") for (const lamp of lamps) {
    const flame = new PointLight(tint("#ffb861"), 5, 3.4, 1.6);
    flame.position.set(lamp.position.x, 0.9, lamp.position.z + 0.25);
    scene.add(flame);
  }
  stand("mailbox", 0.72, MAILBOX, { id: "mail", layers: 2 });
  o.secrets.forEach((s, i) => stand(`thing-${s}`, 0.6, SECRETS[i]!, { id: `secret-${i + 1}` as PinId, layers: 2 }));

  // The painted landscape bends around the back of the page.
  const wall = new CylinderGeometry(8.2, 8.2, 6.3, 48, 1, true, Math.PI - 0.72, 1.44);
  const sky = new Mesh(wall, new MeshBasicMaterial({ map: print(back), side: DoubleSide }));
  if (o.night) (sky.material as MeshBasicMaterial).color.set("#5a6296");
  sky.scale.set(-1, 1, 1);
  sky.position.set(0, 3.15, -DEEP + 8.4);
  sky.userData.back = true;
  scene.add(sky);

  const drift = clouds.map((texture, i) => {
    const cloud = card(texture, 0.85, { layers: 1, lit: false });
    cloud.position.set(i ? 2.2 : -2.6, i ? 4.4 : 5, i ? -5.6 : -5.1);
    if (o.night) cloud.traverse((m) => (m as Mesh<PlaneGeometry, MeshBasicMaterial>).material?.color.set("#7078ac"));
    scene.add(cloud);
    return cloud;
  });

  // People, an animal and something that rides or floats.
  const figure = (texture: Texture, height: number, [x, z]: Place, id?: PinId) => {
    const group = card(texture, height, { layers: 1, glow });
    group.traverse((m) => (m.castShadow = false));
    group.add(footprint(height * 0.62));
    group.position.set(x, 0.015, z);
    if (id) {
      group.userData.id = id;
      pick.push(group);
    }
    scene.add(group);
    return group;
  };
  const strolls = ([["person-1", 0.98, [-3.6, 3], [-1.1, 3]], ["person-2", 0.95, [3.7, 0.55], [1, 0.55]], ["person-3", 1, [0.35, -4.0], [0.35, 1.2]]] as const).map(([name, height, a, b], i) => {
    const [near, far] = i === 2 && world.water && !world.bridge ? [[0.35, -2.4], [0.35, 1.2]] : [a, b];
    return { who: figure(map(name), height, near as Place), from: near as Place, to: far as Place, at: i * 0.31, pace: 0.028 + i * 0.006 };
  });
  const animal = figure(map("animal"), 0.42, [1.35, 4.95]);
  const ride = figure(map("ride"), world.ride.height, [-3, world.ride.z]);
  if (world.ride.floats) ride.children.at(-1)!.visible = false;

  const door = (id: PinId): Place => {
    if (id === "mail") return [MAILBOX[0] - 0.55, MAILBOX[1] + 0.25];
    if (id.startsWith("secret")) return [0, SECRETS[Number(id.at(-1)) - 1]![1] + 0.3];
    if (id === "persona") return door(o.next ?? "a");
    const [x, z] = spotAt[id as SpotId];
    if (world.water && z > world.water[0] && z < world.water[1]) return [Math.sign(x) * 0.6, z > 0 ? world.water[0] - 0.35 : world.water[1] + 0.4];
    return [x * 0.55, z + 0.62];
  };
  const begin = o.from ? door(o.from) : START;
  const me = figure(print(o.traveller), 1.12, begin);
  const [px, pz] = door(o.next ?? "a");
  const friend = figure(map("walk"), 1.1, [px + (px < 0 ? 0.62 : -0.62), pz - 0.06], "persona");

  // Petals, leaves or lanterns in the air.
  const many = moving() ? 46 : 0;
  const bits = new Float32Array(many * 3);
  const pace = Array.from({ length: many }, () => between(0.18, 0.5));
  for (let i = 0; i < many; i++) bits.set([between(-WIDE, WIDE), between(0, 5), between(-DEEP, DEEP)], i * 3);
  const air = new BufferGeometry();
  air.setAttribute("position", new BufferAttribute(bits, 3));
  const rises = world.air === "lanterns";
  const looks = { petals: ["#f7b9c4", 0.13], leaves: ["#d98a2b", 0.17], pollen: ["#fff6cf", 0.09], birds: ["#fff1d8", 0.1], lanterns: ["#ffb45c", 0.13] } as const;
  const [color, size] = looks[world.air];
  scene.add(new Points(air, new PointsMaterial({ color, size, map: speck(), transparent: true, depthWrite: false })));

  const pins: Record<string, Vector3> = {};
  const above = (x: number, y: number, z: number) => new Vector3(x, y, z);
  for (const [id, [x, z]] of Object.entries(spotAt)) pins[id] = id.startsWith("sight") ? above(x, 0.25, z + 0.25) : above(x, 0, z + 0.66);
  pins.mail = above(MAILBOX[0], 0.35, MAILBOX[1]);
  SECRETS.forEach(([x, z], i) => (pins[`secret-${i + 1}`] = above(x, 0.3, z)));
  pins.persona = above(friend.position.x, 1.5, friend.position.z);

  const controls = new MapControls(camera);
  const aim = new Vector3(0, 0.6, -0.4);
  let reach = 30;
  let settled = false;
  const theatre = new Theatre(host, scene, camera, act, (w, h) => {
    // The whole page fits in the part of the screen that nothing covers.
    const { top, bottom, left } = o.covered();
    camera.setViewOffset(w, h, -left / 2, (bottom - top) / 2, w, h);
    const half = Math.tan((camera.fov * Math.PI) / 360);
    // On a narrow screen the outer trees may be cut off: the buildings matter more.
    const sides = w < 600 ? WIDE - 0.55 : WIDE + 0.25;
    const next = Math.max(sides / (half * ((w - left) / h)), 7.2 / (half * ((h - top - bottom) / h)));
    const kept = controls.getDistance() / reach;
    reach = next;
    controls.minDistance = reach * 0.3;
    controls.maxDistance = reach * 1.25;
    if (!settled) place(reach, 0);
    else if (Number.isFinite(kept)) place(Math.min(kept, 1.25) * reach, controls.getAzimuthalAngle());
  });
  theatre.renderer.shadowMap.enabled = true;
  theatre.renderer.shadowMap.type = PCFShadowMap;
  theatre.renderer.shadowMap.autoUpdate = false;

  function place(distance: number, angle: number): void {
    const up = 0.86; // radians from straight above
    camera.position.set(Math.sin(angle) * Math.sin(up), Math.cos(up), Math.cos(angle) * Math.sin(up)).multiplyScalar(distance).add(controls.target);
    camera.lookAt(controls.target);
  }
  controls.target.copy(aim);
  controls.connect(theatre.renderer.domElement);
  Object.assign(controls, { enableDamping: moving(), dampingFactor: 0.12, minAzimuthAngle: -0.62, maxAzimuthAngle: 0.62, minPolarAngle: 0.45, maxPolarAngle: 1.22, maxTargetRadius: 6, zoomSpeed: 0.9 });
  controls.cursor.set(0, 0.5, 0);
  controls.addEventListener("change", theatre.wake);
  place(reach, 0);
  settled = true;
  for (const [id, el] of o.pins) theatre.pins.set(id, { el, at: pins[id]! });

  // A tap is a press that hardly moved.
  const down = new Vector2();
  const canvas = theatre.renderer.domElement;
  canvas.addEventListener("pointerdown", (e) => down.set(e.clientX, e.clientY));
  canvas.addEventListener("pointerup", (e) => {
    if (down.distanceTo(new Vector2(e.clientX, e.clientY)) > 8) return;
    const box = canvas.getBoundingClientRect();
    const ray = new Raycaster();
    ray.setFromCamera(new Vector2(((e.clientX - box.left) / box.width) * 2 - 1, 1 - ((e.clientY - box.top) / box.height) * 2), camera);
    let hit: Object3D | null = ray.intersectObjects(pick)[0]?.object ?? null;
    while (hit && !hit.userData.id) hit = hit.parent;
    if (hit) o.pick(hit.userData.id as PinId);
  });

  /** Height of the bridge under someone's feet. */
  const arch = (z: number) => {
    if (!world.water || !world.bridge) return 0;
    const [far, near] = world.water;
    const t = (z - (far + near) / 2) / (near - far + 0.5);
    return Math.abs(t) < 0.5 ? 0.05 + 0.26 * Math.cos(t * Math.PI) : 0;
  };
  let route: Place[] = [];
  let arrived = () => {};
  let glide: { from: Vector3; to: Vector3; near: number; far: number; t: number } | null = null;
  let turning: { from: number; to: number; t: number } | null = null;
  let opening = moving() && o.fresh ? 0 : 1;
  let steps = 0;

  function glideTo([x, z]: Place, zoom = 0.62): void {
    const to = new Vector3(x * 0.55, 0.6, z - 0.4);
    const near = controls.getDistance();
    if (moving()) glide = { from: controls.target.clone(), to, near, far: Math.min(near, reach * zoom), t: 0 };
    else {
      const angle = controls.getAzimuthalAngle();
      controls.target.copy(to);
      place(Math.min(near, reach * zoom), angle);
    }
    theatre.wake();
  }

  function act(seconds: number, now: number): boolean {
    if (opening < 1) {
      opening = Math.min(1, opening + seconds / 1.9);
      for (const { group, at } of cards) group.rotation.x = -Math.PI / 2 * (1 - spring(Math.min(1, Math.max(0, (opening - at * 0.55) / 0.45))));
      theatre.renderer.shadowMap.needsUpdate = true;
    }
    if (route.length) {
      const [x, z] = route[0]!;
      const { position } = me;
      const [dx, dz] = [x - position.x, z - position.z];
      const far = Math.hypot(dx, dz);
      const step = moving() ? seconds * 2.7 : Infinity;
      if (far <= step) {
        position.x = x;
        position.z = z;
        route.shift();
        if (!route.length) {
          me.rotation.z = 0;
          position.y = 0.015 + arch(position.z);
          const done = arrived;
          arrived = () => {};
          done();
        }
      } else {
        position.x += (dx / far) * step;
        position.z += (dz / far) * step;
        steps += seconds * 11;
        position.y = 0.015 + Math.abs(Math.sin(steps)) * 0.07 + arch(position.z);
        me.rotation.z = Math.sin(steps) * 0.05;
      }
    }
    if (glide) {
      glide.t = Math.min(1, glide.t + seconds / 0.9);
      const k = smooth(glide.t);
      const angle = controls.getAzimuthalAngle();
      controls.target.lerpVectors(glide.from, glide.to, k);
      place(glide.near + (glide.far - glide.near) * k, angle);
      if (glide.t === 1) glide = null;
    }
    if (turning) {
      turning.t = Math.min(1, turning.t + seconds / 0.7);
      const distance = controls.getDistance();
      place(distance, turning.from + (turning.to - turning.from) * smooth(turning.t));
      if (turning.t === 1) turning = null;
    }
    controls.update();
    const yaw = controls.getAzimuthalAngle();
    for (const f of [me, friend, animal, ride, ...strolls.map((s) => s.who)]) f.rotation.y = yaw * 0.9;
    if (moving()) {
      for (const s of strolls) {
        s.at = (s.at + seconds * s.pace * 2) % 2;
        const t = s.at < 1 ? s.at : 2 - s.at;
        s.who.position.x = s.from[0] + (s.to[0] - s.from[0]) * t;
        s.who.position.z = s.from[1] + (s.to[1] - s.from[1]) * t;
        s.who.position.y = 0.015 + Math.abs(Math.sin(now * 5 + s.pace * 90)) * 0.035 + (s.from[0] === s.to[0] ? arch(s.who.position.z) : 0);
        if (s.from[0] !== s.to[0]) s.who.scale.x = (s.to[0] > s.from[0]) === s.at < 1 ? 1 : -1;
      }
      const lap = (now * 0.075) % 2;
      const t = lap < 1 ? lap : 2 - lap;
      ride.position.x = -3.3 + 6.6 * t;
      ride.scale.x = lap < 1 ? 1 : -1;
      ride.position.y = world.ride.floats ? -0.04 + Math.sin(now * 1.6) * 0.03 : 0.015;
      friend.position.y = 0.015 + Math.max(0, Math.sin(now * 2.4)) * 0.03;
      animal.position.y = 0.015 + Math.max(0, Math.sin(now * 1.1) - 0.9) * 0.9;
      trees.forEach((tree, i) => (tree.rotation.z = Math.sin(now * 0.9 + i) * 0.012));
      drift.forEach((cloud, i) => (cloud.position.x = ((((i ? 2.2 : -2.6) + now * (i ? 0.11 : 0.07) + 5.4) % 10.8) + 10.8) % 10.8 - 5.4));
      if (flow) flow.offset.set(now * 0.012, Math.sin(now * 0.5) * 0.02);
      for (let i = 0; i < many; i++) {
        const fall = pace[i]! * seconds * (rises ? -0.6 : 1);
        bits[i * 3]! += Math.sin(now * 0.8 + i) * 0.006;
        bits[i * 3 + 1]! -= fall;
        if (bits[i * 3 + 1]! < 0) bits[i * 3 + 1] = 5;
        if (bits[i * 3 + 1]! > 5.2) bits[i * 3 + 1] = 0.6;
      }
      air.getAttribute("position").needsUpdate = true;
    }
    return moving() || route.length > 0;
  }

  if (opening === 0) for (const { group } of cards) group.rotation.x = -Math.PI / 2;
  theatre.renderer.shadowMap.needsUpdate = true;
  theatre.wake();

  return {
    walk(to) {
      arrived();
      const [x, z] = door(to);
      const { position: p } = me;
      route = Math.abs(p.z - z) < 0.2 && Math.sign(p.x) === Math.sign(x) ? [[x, z]] : [[0, p.z], [0, z], [x, z]];
      if (Math.abs(p.x) < 0.05) route.shift();
      glideTo([x, z]);
      return new Promise((resolve) => {
        arrived = resolve;
        theatre.wake();
      });
    },
    look: (id) => {
      const at = pins[id]!;
      glideTo([at.x, at.z], 0.8);
    },
    zoom(factor) {
      const distance = Math.min(controls.maxDistance, Math.max(controls.minDistance, controls.getDistance() * factor));
      if (moving()) glide = { from: controls.target.clone(), to: controls.target.clone(), near: controls.getDistance(), far: distance, t: 0 };
      else place(distance, controls.getAzimuthalAngle());
      theatre.wake();
    },
    turn() {
      const from = controls.getAzimuthalAngle();
      const to = from > 0.3 ? -0.5 : from < -0.3 ? 0 : 0.5;
      if (moving()) turning = { from, to, t: 0 };
      else place(controls.getDistance(), to);
      theatre.wake();
    },
    close() {
      controls.dispose();
      theatre.close();
    },
  };
}

/** Mirrored copies make any painting repeat without a seam. */
function mirrored(image: HTMLImageElement, scale: number): HTMLCanvasElement {
  const [w, h] = [Math.round(image.naturalWidth * scale), Math.round(image.naturalHeight * scale)];
  const c = Object.assign(document.createElement("canvas"), { width: w * 2, height: h * 2 });
  const g = c.getContext("2d")!;
  for (const [x, y] of [[0, 0], [1, 0], [0, 1], [1, 1]] as const) {
    g.setTransform(x ? -1 : 1, 0, 0, y ? -1 : 1, x ? w * 2 : 0, y ? h * 2 : 0);
    g.drawImage(image, 0, 0, w, h);
  }
  return c;
}

function tiled(image: HTMLImageElement, scale: number): Texture {
  const texture = print(mirrored(image, scale));
  texture.wrapS = texture.wrapT = RepeatWrapping;
  return texture;
}

/** Paints the page: land, streets to every door, and a gilded border. */
function drawPage(world: (typeof WORLDS)[string], land: HTMLImageElement, road: HTMLImageElement): Texture {
  const unit = 112;
  const c = Object.assign(document.createElement("canvas"), { width: WIDE * 2 * unit, height: DEEP * 2 * unit });
  const g = c.getContext("2d")!;
  g.fillStyle = g.createPattern(mirrored(land, 0.6), "repeat")!;
  g.fillRect(0, 0, c.width, c.height);
  const at = ([x, z]: Place): Place => [(x + WIDE) * unit, (z + DEEP) * unit];
  const spots = { ...SPOTS, ...world.moved } as Record<string, Place>;
  const lines: Place[][] = [[[0, 6.4], [0, world.water && !world.bridge && world.water[0] < 0 ? world.water[1] + 0.3 : -5.4]]];
  for (const [id, [x, z]] of Object.entries(spots)) if (!id.startsWith("sight")) lines.push([[0, z + 0.62], [x * 1.25, z + 0.62]]);
  if (!world.ride.floats) lines.push([[-WIDE, world.ride.z], [WIDE, world.ride.z]]);
  const draw = (width: number, style: string | CanvasPattern) => {
    g.lineWidth = width * unit;
    g.strokeStyle = style;
    g.beginPath();
    for (const [from, to] of lines) {
      g.moveTo(...at(from!));
      g.lineTo(...at(to!));
    }
    g.stroke();
    g.beginPath();
    g.fillStyle = style;
    for (const [x, z, r] of [[0, 4.95, 1.15], [0, 0.3, 0.85]] as const) {
      const [cx, cy] = at([x, z]);
      g.moveTo(cx + r * unit, cy);
      g.arc(cx, cy, (r + (width - 0.86) / 2) * unit, 0, 7);
    }
    g.fill();
  };
  g.lineCap = "round";
  draw(1.0, "rgb(74 48 24 / .55)");
  draw(0.86, g.createPattern(mirrored(road, 0.45), "repeat")!);
  g.strokeStyle = "#f3e4c1";
  g.lineWidth = 0.2 * unit;
  g.strokeRect(0.1 * unit, 0.1 * unit, c.width - 0.2 * unit, c.height - 0.2 * unit);
  g.strokeStyle = "#b8892f";
  for (const inset of [0.07, 0.17]) {
    g.lineWidth = 0.025 * unit;
    g.strokeRect(inset * unit, inset * unit, c.width - 2 * inset * unit, c.height - 2 * inset * unit);
  }
  const texture = new CanvasTexture(c);
  texture.colorSpace = SRGBColorSpace;
  texture.anisotropy = 8;
  return texture;
}

/** A low stone bridge over the water, in line with the main street. */
function bridge(far: number, near: number): Mesh {
  const deck = new PlaneGeometry(1.15, near - far + 0.5, 1, 14);
  const at = deck.getAttribute("position") as BufferAttribute;
  for (let i = 0; i < at.count; i++) at.setZ(i, 0.05 + 0.26 * Math.cos(((at.getY(i) / (near - far + 0.5)) * Math.PI)));
  deck.computeVertexNormals();
  const mesh = new Mesh(deck, new MeshLambertMaterial({ color: "#d9c39a", side: DoubleSide }));
  mesh.rotation.x = -Math.PI / 2;
  mesh.position.set(0, 0, (far + near) / 2);
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  return mesh;
}

function speck(): Texture {
  const c = Object.assign(document.createElement("canvas"), { width: 32, height: 32 });
  const g = c.getContext("2d")!;
  g.fillStyle = "#fff";
  g.beginPath();
  g.ellipse(16, 16, 13, 8, 0.6, 0, 7);
  g.fill();
  return new CanvasTexture(c);
}
