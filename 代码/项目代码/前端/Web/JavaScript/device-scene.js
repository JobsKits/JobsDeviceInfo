/* JobsDeviceInfo · Created by Jobs. */
import * as THREE from 'three';
import { createDevice, createSignals } from './device-model.js';

function startScene() {
  const stage = document.getElementById('deviceStage');
  const preview = stage.querySelector('img');
  const canvas = document.getElementById('deviceCanvas');
  const controls = stage.querySelector('.scene-controls');
  const reset = document.getElementById('resetView');
  const motion = document.getElementById('toggleMotion');
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  let reduceMotion = reduced.matches;
  const context = canvas.getContext('webgl2', { alpha: true, antialias: true, powerPreference: 'low-power' });
  if (!context) return;

  const renderer = new THREE.WebGLRenderer({ canvas, context, alpha: true, antialias: true });
  const camera = new THREE.PerspectiveCamera(24, 1, .1, 30);
  const scene = new THREE.Scene();
  const key = new THREE.DirectionalLight(0xe2faff, 3);
  key.position.set(-3, 5, 5);
  const device = createDevice();
  scene.add(key, new THREE.HemisphereLight(0xdbeaff, 0x3f73ff, 2), device.phone);
  const updateSignals = createSignals(scene);

  let yaw = 0;
  let pitch = 0;
  let drag = null;
  let time = 0;
  let lastDraw = 0;
  let frame = 0;
  let paused = false;
  let visible = false;
  let active = true;
  let failed = false;

  function present(available) {
    preview.hidden = available;
    canvas.hidden = !available;
    controls.hidden = !available;
  }

  function draw() {
    device.phone.rotation.set(.19 + pitch, -.43 + yaw + .085 * Math.sin(.74 * time), -.24, 'ZXY');
    device.phone.position.y = Math.sin(1.3 * time) * .075;
    device.update(time);
    updateSignals(time);
    renderer.render(scene, camera);
  }

  function animate(now) {
    frame = 0;
    if (failed || !active || !visible || document.hidden || context.isContextLost()) return;
    const running = !paused && !reduceMotion && !drag;
    if (running) frame = requestAnimationFrame(animate);
    if (lastDraw && now - lastDraw < 32 && running) return;
    if (lastDraw && running) time += Math.min((now - lastDraw) / 1000, .1);
    lastDraw = now;
    try {
      draw();
      if (canvas.hidden) present(true);
    } catch {
      failed = true;
      present(false);
      renderer.dispose();
    }
  }

  // 静止时按需重绘，离屏、切后台和页面缓存期间不累计时间。
  function invalidate() {
    lastDraw = 0;
    if (!frame && !failed && active && visible && !document.hidden && !context.isContextLost()) {
      frame = requestAnimationFrame(animate);
    }
  }

  function resize() {
    const { clientWidth: width, clientHeight: height } = stage;
    if (!width || !height) return;
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.75));
    renderer.setSize(width, height, false);
    camera.aspect = width / height;
    camera.position.z = Math.max(12.36, 17.3 / camera.aspect);
    camera.updateProjectionMatrix();
    invalidate();
  }

  function updatePhase() {
    device.setPhase(stage.dataset.phase);
    invalidate();
  }

  function updateMotion() {
    reduceMotion = reduced.matches;
    motion.hidden = reduceMotion;
    motion.classList.toggle('paused', paused);
    motion.title = paused ? '继续动画' : '暂停动画';
    motion.setAttribute('aria-label', motion.title);
    invalidate();
  }

  function resetView() {
    yaw = pitch = time = 0;
    invalidate();
  }

  canvas.addEventListener('pointerdown', event => {
    if (!event.isPrimary || event.button !== 0) return;
    canvas.setPointerCapture(event.pointerId);
    drag = { id: event.pointerId, x: event.clientX, y: event.clientY, yaw, pitch };
  });
  canvas.addEventListener('pointermove', event => {
    if (drag?.id !== event.pointerId) return;
    yaw = drag.yaw + (event.clientX - drag.x) / stage.clientHeight * 5;
    pitch = THREE.MathUtils.clamp(drag.pitch + (event.clientY - drag.y) * .006, -.8, .8);
    invalidate();
  });
  canvas.addEventListener('lostpointercapture', event => {
    if (drag?.id !== event.pointerId) return;
    drag = null;
    invalidate();
  });
  canvas.addEventListener('keydown', event => {
    if (event.key === 'Home') resetView();
    else if (event.key === 'ArrowLeft' || event.key === 'ArrowRight') {
      yaw += (event.key === 'ArrowLeft' ? -1 : 1) * Math.PI / 8;
      invalidate();
    } else return;
    event.preventDefault();
  });
  reset.addEventListener('click', resetView);
  motion.addEventListener('click', () => {
    paused = !paused;
    updateMotion();
  });
  canvas.addEventListener('webglcontextlost', event => {
    event.preventDefault();
    present(false);
  });
  canvas.addEventListener('webglcontextrestored', resize);
  new MutationObserver(updatePhase).observe(stage, { attributes: true, attributeFilter: ['data-phase'] });
  new ResizeObserver(resize).observe(stage);
  new IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting;
    invalidate();
  }).observe(stage);
  reduced.addEventListener('change', updateMotion);
  document.addEventListener('visibilitychange', invalidate);
  window.addEventListener('pagehide', () => {
    active = false;
    cancelAnimationFrame(frame);
    frame = 0;
    drag = null;
  });
  window.addEventListener('pageshow', () => {
    active = true;
    resize();
  });
  updatePhase();
  updateMotion();
  resize();
}

function init() {
  try {
    startScene();
  } catch {
    // 不支持 WebGL 或浏览器图形资源不足时继续显示原有 SVG。
    console.warn('三维预览不可用，使用静态设备示意图。');
  }
}

if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init, { once: true });
else init();
