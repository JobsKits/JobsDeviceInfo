/* JobsDeviceInfo · Created by Jobs. */
import * as THREE from 'three';

function panel(width, height, radius, depth = 0) {
  const x = width / 2;
  const y = height / 2;
  const outline = new THREE.Shape();
  outline.absarc(x - radius, y - radius, radius, 0, Math.PI / 2);
  outline.absarc(-x + radius, y - radius, radius, Math.PI / 2, Math.PI);
  outline.absarc(-x + radius, -y + radius, radius, Math.PI, 1.5 * Math.PI);
  outline.absarc(x - radius, -y + radius, radius, 1.5 * Math.PI, Math.PI * 2);
  outline.closePath();
  if (depth) {
    const bevel = Math.min(.026, depth / 4);
    return new THREE.ExtrudeGeometry(outline, {
      depth: depth - 2 * bevel, bevelSegments: 4, bevelSize: bevel, bevelThickness: bevel
    }).center();
  }
  const geometry = new THREE.ShapeGeometry(outline);
  const { position, uv } = geometry.attributes;
  for (let i = 0; i < position.count; i++) {
    uv.setXY(i, position.getX(i) / width + .5, position.getY(i) / height + .5);
  }
  return geometry;
}

function mount(parent, geometry, material, x = 0, y = 0, z = 0) {
  const mesh = new THREE.Mesh(geometry, material);
  mesh.position.set(x, y, z);
  parent.add(mesh);
  return mesh;
}

function texture(width, height, draw) {
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  draw(canvas.getContext('2d'));
  const map = new THREE.CanvasTexture(canvas);
  map.colorSpace = THREE.SRGBColorSpace;
  return map;
}

function gradient(fill, stops) {
  for (const [fraction, color] of stops) fill.addColorStop(fraction, color);
  return fill;
}

// 屏幕仅使用阶段名绘制，不把配对码、硬件字段或设备纹理带进场景。
function paintDisplay(ctx, phase) {
  const highlight = phase === 'received' ? '#74ffe1'
    : phase === 'error' || phase === 'demo' ? '#ffdf99' : '#b3faff';
  ctx.fillStyle = gradient(ctx.createLinearGradient(0, 0, 430, 1024), [
    [0, '#032664'], [.21, '#1449cc'], [.49, '#071e6a'], [.81, '#103dd3'], [1, '#080f3f']
  ]);
  ctx.fillRect(0, 0, 512, 1024);
  ctx.save();
  ctx.globalCompositeOperation = 'screen';
  for (const [x, y, r, color] of [[480, 100, 460, '#0968ff'], [16, 776, 260, '#00c4ff'], [495, 900, 350, '#6136fd']]) {
    ctx.fillStyle = gradient(ctx.createRadialGradient(x, y, 0, x, y, r), [[0, color], [1, '#000000']]);
    ctx.fillRect(0, 0, 512, 1024);
  }
  for (const [x, y] of [[0, 0], [512, 1024]]) {
    ctx.save();
    ctx.translate(x, y);
    if (x) ctx.rotate(Math.PI);
    for (let i = 0; i < 78; i++) {
      ctx.beginPath();
      ctx.moveTo(-10, 365 - i * 1.6);
      ctx.bezierCurveTo(245, 184 - i * 1.7, 330 + i * 4, 355, 560, -55 + i * 3.5);
      ctx.lineWidth = i === 0 ? 3 : 1.35;
      ctx.strokeStyle = i === 0 ? '#b1ecff' : 'rgba(94,210,255,' + .7 * Math.exp(-.056 * i) + ')';
      ctx.stroke();
    }
    ctx.restore();
  }
  ctx.restore();
  ctx.save();
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  ctx.strokeStyle = highlight;
  ctx.lineWidth = 8;
  ctx.shadowColor = '#63ddff';
  ctx.shadowBlur = 16;
  ctx.stroke(new Path2D('M100 408v-34q0-18 18-18h36 M358 356h36q18 0 18 18v34 M412 616v34q0 18-18 18h-36 M154 668h-36q-18 0-18-18v-34'));
  const glyphs = {
    idle: 'M256 403l97 55v109l-97 55-97-55V458z M159 458l97 55 97-55 M256 513v109',
    waiting: 'M175 500a82 82 0 0 1 150-35l11 17 M336 431v51h-51 M337 524a82 82 0 0 1-150 35l-11-17 M176 593v-51h51',
    received: 'M256 414a98 98 0 1 0 .1 0 M208 510l33 34 65-70',
    error: 'M202 458l108 108m0-108L202 566',
    demo: 'M196 418v188l154-94z'
  };
  ctx.lineWidth = 10;
  ctx.strokeStyle = '#fff';
  ctx.stroke(new Path2D(glyphs[phase] || glyphs.idle));
  ctx.beginPath();
  ctx.moveTo(187, 1002);
  ctx.lineTo(325, 1002);
  ctx.lineWidth = 8;
  ctx.stroke();
  ctx.restore();
}

export function createDevice() {
  const phone = new THREE.Group();
  const solid = color => new THREE.MeshBasicMaterial({ color });
  const metal = new THREE.MeshMatcapMaterial({
    matcap: texture(256, 256, ctx => {
      ctx.fillStyle = gradient(ctx.createLinearGradient(71, 0, 175, 256), [
        [0, '#09194c'], [.17, '#defbff'], [.27, '#728bc3'], [.46, '#efffff'],
        [.51, '#415578'], [.64, '#12234c'], [.81, '#7794b9'], [.92, '#e0fbff'], [1, '#324597']
      ]);
      ctx.fillRect(0, 0, 256, 256);
    })
  });
  const black = solid('#05091a');
  mount(phone, panel(2.04, 4.15, .355, .246), metal);
  mount(phone, panel(2.04, 4.15, .355, .055), black, 0, 0, .122);
  const display = texture(512, 1024, ctx => paintDisplay(ctx, 'idle'));
  mount(phone, panel(1.935, 4.04, .305), new THREE.MeshBasicMaterial({ map: display }), 0, 0, .152);
  mount(phone, panel(.53, .145, .072), black, 0, 1.885, .155);
  mount(phone, new THREE.CircleGeometry(.034, 24), solid('#1c3155'), .188, 1.885, .158);
  for (const [x, y, h] of [[1.056, .4, .55], [-1.056, 1.2, .19], [-1.056, .67, .34], [-1.056, .21, .34]]) {
    mount(phone, panel(.1, h, .046, .035), metal, x, y).rotation.y = Math.PI / 2;
  }

  // 旋转到背面时保留独立的相机模组、镜圈与玻璃层。
  const back = new THREE.Group();
  back.rotation.y = Math.PI;
  back.position.z = -.124;
  phone.add(back);
  const shell = new THREE.MeshPhongMaterial({ color: 0x3355a4, shininess: 28 });
  mount(back, panel(2.02, 4.13, .345), shell);
  mount(back, panel(.83, 1.3, .26, .1), shell, -.48, 1.3, .045);
  const lens = solid('#1f3671');
  const glint = solid('#91ccff');
  for (const y of [1.025, 1.575]) {
    for (const [r, z, material] of [[.255, .123, metal], [.222, .158, black], [.13, .17, lens], [.079, .184, black]]) {
      mount(back, new THREE.CylinderGeometry(r, r, .055, 40), material, -.48, y, z).rotation.x = Math.PI / 2;
    }
    mount(back, new THREE.CircleGeometry(.028, 20), glint, -.535, y + .06, .219);
  }
  mount(back, new THREE.CircleGeometry(.096, 24), solid('#deefff'), .12, 1.65, .01);
  const beam = mount(phone, new THREE.PlaneGeometry(1.81, .38), new THREE.MeshBasicMaterial({
    map: texture(32, 128, ctx => {
      ctx.fillStyle = gradient(ctx.createLinearGradient(0, 0, 0, 128), [
        [0, '#65deff00'], [.76, '#65deff70'], [.8, '#ffffff'], [.84, '#91eeff88'], [1, '#65deff00']
      ]);
      ctx.fillRect(0, 0, 32, 128);
    }),
    transparent: true, blending: THREE.AdditiveBlending, depthWrite: false
  }), 0, 0, .161);
  beam.visible = false;
  return {
    phone,
    setPhase(phase) {
      paintDisplay(display.image.getContext('2d'), phase);
      display.needsUpdate = true;
      beam.visible = phase === 'waiting';
    },
    update(t) {
      if (beam.visible) beam.position.y = 1.32 * Math.sin(t * 2.25);
    }
  };
}

function signalTile(glyph) {
  const group = new THREE.Group();
  const edge = new THREE.MeshPhongMaterial({ color: '#2b69d3', specular: '#a5e6ff', shininess: 14 });
  mount(group, panel(.68, .68, .16, .09), edge);
  const face = texture(200, 200, ctx => {
    ctx.fillStyle = gradient(ctx.createLinearGradient(0, 0, 200, 210), [
      [0, '#68cdff'], [.12, '#469aff'], [.6, '#255dea'], [1, '#142880']
    ]);
    ctx.fillRect(0, 0, 200, 200);
    ctx.lineWidth = 8;
    ctx.lineJoin = 'round';
    ctx.lineCap = 'round';
    ctx.strokeStyle = '#e3faff';
    ctx.stroke(new Path2D(glyph));
  });
  mount(group, panel(.715, .715, .181), new THREE.MeshBasicMaterial({ map: face }), 0, 0, .046);
  return group;
}

export function createSignals(scene) {
  const chip = signalTile('M60 60h80v80H60z M83 83h34v34H83z M80 44v15m40-15v15M80 141v15m40-15v15M44 80h15m-15 40h15m82-40h15m-15 40h15');
  const shield = signalTile('M100 45Q80 60 54 62v31q0 41 46 64 46-23 46-64V62q-26-2-46-17z M79 98l15 15 27-29');
  chip.rotation.set(.16, .45, -.19);
  shield.rotation.set(-.14, -.38, .19);
  scene.add(chip, shield);

  const glow = texture(64, 64, ctx => {
    ctx.fillStyle = gradient(ctx.createRadialGradient(32, 32, 0, 32, 32, 32), [
      [0, '#ffffff'], [.13, '#b6faff'], [.2, '#5ebaffaa'], [1, '#1969ff00']
    ]);
    ctx.fillRect(0, 0, 64, 64);
  });
  const light = new THREE.SpriteMaterial({ map: glow, blending: THREE.AdditiveBlending, depthWrite: false });
  const paths = [];
  for (let i = 0; i < 3; i++) {
    const curve = new THREE.EllipseCurve(0, 0, 3.34 - i * .27, 2.86 - i * .25);
    const points = curve.getPoints(192).map(p => new THREE.Vector3(p.x, p.y, 0));
    const orbit = new THREE.Line(new THREE.BufferGeometry().setFromPoints(points),
      new THREE.LineBasicMaterial({ color: '#80c4ff', transparent: true, opacity: [.63, .25, .39][i], depthWrite: false }));
    orbit.rotation.set(-1.22 - .09 * i, 0, .29 - i * .24, 'ZXY');
    scene.add(orbit);
    const star = new THREE.Sprite(light);
    star.scale.setScalar(.53 - i * .075);
    orbit.add(star);
    paths.push({ curve, star });
  }
  const stars = [];
  for (let i = 1; i <= 110; i++) {
    const angle = i * 2.4;
    const r = Math.sqrt(i / 110);
    stars.push(3.9 * r * Math.cos(angle), 2.38 * r * Math.sin(angle), -1.5);
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(stars, 3));
  scene.add(new THREE.Points(geometry, new THREE.PointsMaterial({ color: '#92ccff', size: .017, transparent: true, opacity: .68 })));

  return t => {
    chip.position.set(-2.16, .92 + .075 * Math.sin(t), .82);
    shield.position.set(2.24, -.85 + .075 * Math.cos(t), .85);
    paths.forEach(({ curve, star }, i) => {
      const p = curve.getPoint(.04 + .39 * i + t * (.055 + i * .018));
      star.position.set(p.x, p.y, 0);
    });
  };
}
