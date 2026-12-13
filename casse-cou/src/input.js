// CASSE-COU — entrées : joystick tactile dynamique, caméra au glisser, boutons multi-touch,
// clavier (ZQSD + WASD) et souris (verrouillage du pointeur sur PC).
const BTN = ['jump', 'down', 'punch', 'shock', 'tk', 'beam', 'turbo', 'slowmo', 'ragdoll', 'pause'];

export class Input {
  constructor(root, canvas) {
    this.move = { x: 0, y: 0 };
    this.look = { x: 0, y: 0 };
    this.held = {}; this.pressed = {}; this.released = {};
    for (const b of BTN) { this.held[b] = false; this.pressed[b] = false; this.released[b] = false; }
    this.sensitivity = 1; this.invertY = false;
    this.enabled = false;
    this.touchMode = matchMedia('(pointer:coarse)').matches;
    this.keys = new Set();
    this.joy = { id: null, ox: 0, oy: 0, x: 0, y: 0 };
    this.cam = { id: null, x: 0, y: 0 };
    this.root = root; this.canvas = canvas;
    this.stick = root.querySelector('#stick');
    this.knob = root.querySelector('#knob');
    this.locked = false;

    const zone = root.querySelector('#touchzone');
    zone.addEventListener('pointerdown', (e) => this.onDown(e));
    window.addEventListener('pointermove', (e) => this.onMove(e), { passive: false });
    window.addEventListener('pointerup', (e) => this.onUp(e));
    window.addEventListener('pointercancel', (e) => this.onUp(e));

    for (const el of root.querySelectorAll('[data-btn]')) {
      const name = el.dataset.btn;
      const down = (e) => {
        e.preventDefault(); e.stopPropagation();
        el.setPointerCapture?.(e.pointerId);
        el.classList.add('on');
        this.setBtn(name, true);
        if (navigator.vibrate && this.vibrate) navigator.vibrate(8);
      };
      const up = (e) => { e.preventDefault(); el.classList.remove('on'); this.setBtn(name, false); };
      el.addEventListener('pointerdown', down);
      el.addEventListener('pointerup', up);
      el.addEventListener('pointercancel', up);
      el.addEventListener('lostpointercapture', () => { if (this.held[name]) { el.classList.remove('on'); this.setBtn(name, false); } });
      el.addEventListener('contextmenu', (e) => e.preventDefault());
    }

    window.addEventListener('keydown', (e) => this.onKey(e, true));
    window.addEventListener('keyup', (e) => this.onKey(e, false));
    window.addEventListener('blur', () => this.clearAll());
    document.addEventListener('visibilitychange', () => { if (document.hidden) this.clearAll(); });

    // souris (PC)
    canvas.addEventListener('mousedown', (e) => {
      if (!this.enabled || this.touchMode) return;
      if (!this.locked) { canvas.requestPointerLock?.(); return; }
      if (e.button === 0) this.setBtn('punch', true);
      if (e.button === 2) this.setBtn('tk', true);
    });
    canvas.addEventListener('mouseup', (e) => {
      if (e.button === 0) this.setBtn('punch', false);
      if (e.button === 2) this.setBtn('tk', false);
    });
    canvas.addEventListener('contextmenu', (e) => e.preventDefault());
    document.addEventListener('pointerlockchange', () => { this.locked = document.pointerLockElement === canvas; });
    document.addEventListener('mousemove', (e) => {
      if (!this.locked || !this.enabled) return;
      this.look.x += e.movementX * 0.0024 * this.sensitivity;
      this.look.y += e.movementY * 0.0024 * this.sensitivity * (this.invertY ? -1 : 1);
    });
  }

  setBtn(name, on) {
    if (on && !this.held[name]) this.pressed[name] = true;
    if (!on && this.held[name]) this.released[name] = true;
    this.held[name] = on;
  }

  clearAll() {
    for (const b of BTN) { if (this.held[b]) this.released[b] = true; this.held[b] = false; }
    this.keys.clear();
    this.joy.id = null; this.cam.id = null;
    this.move.x = this.move.y = 0;
    this.stick.classList.remove('active');
    for (const el of this.root.querySelectorAll('[data-btn].on')) el.classList.remove('on');
  }

  onDown(e) {
    if (!this.enabled) return;
    this.touchMode = this.touchMode || e.pointerType === 'touch';
    const left = e.clientX < innerWidth * 0.42;
    if (left && this.joy.id === null) {
      this.joy.id = e.pointerId; this.joy.ox = e.clientX; this.joy.oy = e.clientY; this.joy.x = 0; this.joy.y = 0;
      this.stick.style.transform = `translate(${e.clientX - 70}px, ${e.clientY - 70}px)`;
      this.knob.style.transform = 'translate(0px,0px)';
      this.stick.classList.add('active');
    } else if (this.cam.id === null) {
      this.cam.id = e.pointerId; this.cam.x = e.clientX; this.cam.y = e.clientY;
    }
  }

  onMove(e) {
    if (e.pointerId === this.joy.id) {
      e.preventDefault();
      let dx = e.clientX - this.joy.ox, dy = e.clientY - this.joy.oy;
      const max = 56, d = Math.hypot(dx, dy);
      // le joystick suit le doigt s'il dépasse (pas de blocage en bord)
      if (d > max * 1.6) { const k = (d - max * 1.6) / d; this.joy.ox += dx * k; this.joy.oy += dy * k; dx = e.clientX - this.joy.ox; dy = e.clientY - this.joy.oy; this.stick.style.transform = `translate(${this.joy.ox - 70}px, ${this.joy.oy - 70}px)`; }
      const dd = Math.hypot(dx, dy), cl = Math.min(dd, max);
      const nx = dd > 0 ? dx / dd : 0, ny = dd > 0 ? dy / dd : 0;
      this.knob.style.transform = `translate(${nx * cl}px, ${ny * cl}px)`;
      // zone morte + courbe douce
      const m = Math.max(0, (cl / max - 0.12) / 0.88);
      this.joy.x = nx * m; this.joy.y = -ny * m;
    } else if (e.pointerId === this.cam.id) {
      e.preventDefault();
      const dx = e.clientX - this.cam.x, dy = e.clientY - this.cam.y;
      this.cam.x = e.clientX; this.cam.y = e.clientY;
      this.look.x += dx * 0.0065 * this.sensitivity;
      this.look.y += dy * 0.0065 * this.sensitivity * (this.invertY ? -1 : 1);
    }
  }

  onUp(e) {
    if (e.pointerId === this.joy.id) { this.joy.id = null; this.joy.x = this.joy.y = 0; this.stick.classList.remove('active'); }
    if (e.pointerId === this.cam.id) this.cam.id = null;
  }

  onKey(e, down) {
    if (e.repeat) return;
    const k = e.code;
    if (down) this.keys.add(k); else this.keys.delete(k);
    const map = {
      Space: 'jump', KeyC: 'down', KeyX: 'down', KeyF: 'shock', KeyE: 'tk', KeyR: 'beam', ShiftLeft: 'turbo', ShiftRight: 'turbo',
      KeyT: 'slowmo', KeyG: 'ragdoll', Escape: 'pause', KeyP: 'pause',
    };
    if (map[k]) { this.setBtn(map[k], down); if (this.enabled && k !== 'Escape') e.preventDefault(); }
  }

  // à appeler une fois par image
  poll() {
    let kx = 0, ky = 0;
    const K = this.keys;
    if (K.has('KeyW') || K.has('KeyZ') || K.has('ArrowUp')) ky += 1;
    if (K.has('KeyS') || K.has('ArrowDown')) ky -= 1;
    if (K.has('KeyA') || K.has('KeyQ') || K.has('ArrowLeft')) kx -= 1;
    if (K.has('KeyD') || K.has('ArrowRight')) kx += 1;
    if (kx || ky) { const l = Math.hypot(kx, ky); this.move.x = kx / l; this.move.y = ky / l; }
    else { this.move.x = this.joy.x; this.move.y = this.joy.y; }
  }

  consume() {
    const l = { x: this.look.x, y: this.look.y };
    this.look.x = this.look.y = 0;
    return l;
  }

  endFrame() { for (const b of BTN) { this.pressed[b] = false; this.released[b] = false; } }
}
