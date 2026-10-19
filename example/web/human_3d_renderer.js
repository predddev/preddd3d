/**
 * human_3d_renderer.js
 * 3D WebGL Humanoid Skeletal Engine powered by Three.js
 * Universal, generalized kinematics for any humanoid GLB model
 * (Supports Mixamo, ReadyPlayerMe, Blender Rigify, Unreal Engine, and VRM rigs).
 */

(function () {
  let scene, camera, renderer, controls;
  let modelRoot = null;
  const bones = {};
  const initialRotations = {};
  const initialPositions = {};
  let isAutoRotate = false;
  let currentPose = null;

  const deg2rad = (deg) => (deg * Math.PI) / 180.0;
  const rad2deg = (rad) => (rad * 180.0) / Math.PI;

  // Universal kinematic calibration dictionary
  let cal = {
    lArm: { flexAxis: 'x', flexSign: 1, abdAxis: 'z', abdSign: -1, hangDrop: 0 },
    rArm: { flexAxis: 'x', flexSign: -1, abdAxis: 'z', abdSign: -1, hangDrop: 0 },
    lElbow: { axis: 'x', sign: 1 },
    rElbow: { axis: 'x', sign: -1 },
    lHip: { flexAxis: 'x', flexSign: 1, abdAxis: 'z', abdSign: 1 },
    rHip: { flexAxis: 'x', flexSign: 1, abdAxis: 'z', abdSign: 1 },
    lKnee: { axis: 'x', sign: -1 },
    rKnee: { axis: 'x', sign: -1 },
    lAnkle: { axis: 'x', sign: 1 },
    rAnkle: { axis: 'x', sign: 1 },
  };

  // Expose API immediately to avoid NoSuchMethodError
  window.initHuman3DViewer = function (containerOrId) {
    init(containerOrId);
  };

  window.updateHumanPose = function (poseData) {
    let p = poseData;
    if (typeof poseData === 'string') {
      try {
        p = JSON.parse(poseData);
      } catch (e) {
        console.error('human_3d_renderer: JSON parse error', e);
        return;
      }
    }
    applyPose(p);
  };

  window.set3DAutoRotate = function (enable) {
    isAutoRotate = !!enable;
    if (controls) controls.autoRotate = isAutoRotate;
  };

  window.reset3DCamera = function () {
    if (controls && camera) {
      camera.position.set(0, 1.3, 2.6);
      controls.target.set(0, 1.0, 0);
      controls.update();
    }
  };

  let currentContainer = null;

  function init(containerOrId) {
    if (typeof THREE === 'undefined' || typeof THREE.GLTFLoader === 'undefined' || typeof THREE.OrbitControls === 'undefined') {
      console.log('human_3d_renderer: Waiting for THREE.js libraries to load...');
      setTimeout(() => init(containerOrId), 100);
      return;
    }

    let container = null;
    if (typeof containerOrId === 'string') {
      container = document.getElementById(containerOrId);
      if (!container) container = document.querySelector(`[id="${containerOrId}"]`);
      if (!container) {
        const allElements = document.querySelectorAll('*');
        for (let i = 0; i < allElements.length; i++) {
          const shadow = allElements[i].shadowRoot;
          if (shadow) {
            container = shadow.getElementById ? shadow.getElementById(containerOrId) : shadow.querySelector(`[id="${containerOrId}"]`);
            if (container) break;
          }
        }
      }
    } else if (containerOrId && containerOrId.nodeType) {
      container = containerOrId;
    }

    if (!container) {
      console.log('human_3d_renderer: Waiting for container mount...');
      setTimeout(() => init(containerOrId), 150);
      return;
    }

    // HOT RESTART SUPPORT: re-attach existing canvas and controls
    if (renderer && scene && camera) {
      currentContainer = container;
      if (!container.contains(renderer.domElement)) {
        container.innerHTML = '';
        container.appendChild(renderer.domElement);
      }
      if (controls) controls.dispose();
      controls = new THREE.OrbitControls(camera, renderer.domElement);
      controls.enableDamping = true;
      controls.dampingFactor = 0.06;
      controls.target.set(0, 1.0, 0);
      controls.minDistance = 0.8;
      controls.maxDistance = 6.0;
      controls.maxPolarAngle = Math.PI / 2 + 0.15;
      controls.autoRotate = isAutoRotate;
      controls.update();

      const w = container.clientWidth || 800;
      const h = container.clientHeight || 600;
      if (w > 0 && h > 0) {
        camera.aspect = w / h;
        camera.updateProjectionMatrix();
        renderer.setSize(w, h);
      }

      if (currentPose) applyPose(currentPose);
      else applyNeutralStance();

      console.log('human_3d_renderer: Hot restart handled - re-attached 3D canvas successfully!');
      return;
    }

    currentContainer = container;

    // 1. Scene & Camera
    scene = new THREE.Scene();
    const width = container.clientWidth || 800;
    const height = container.clientHeight || 600;

    camera = new THREE.PerspectiveCamera(40, width / height, 0.1, 50);
    camera.position.set(0, 1.3, 2.6);

    // 2. WebGL Renderer
    renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true, powerPreference: 'high-performance' });
    renderer.setSize(width, height);
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.1;

    container.innerHTML = '';
    container.appendChild(renderer.domElement);

    // 3. OrbitControls
    controls = new THREE.OrbitControls(camera, renderer.domElement);
    controls.enableDamping = true;
    controls.dampingFactor = 0.06;
    controls.target.set(0, 1.0, 0);
    controls.minDistance = 0.8;
    controls.maxDistance = 6.0;
    controls.maxPolarAngle = Math.PI / 2 + 0.15;
    controls.autoRotate = false;
    controls.autoRotateSpeed = 2.0;

    // 4. Lighting
    scene.add(new THREE.AmbientLight(0xffffff, 0.8));
    const hemiLight = new THREE.HemisphereLight(0xffffff, 0x30363d, 1.0);
    hemiLight.position.set(0, 20, 0);
    scene.add(hemiLight);

    const keyLight = new THREE.DirectionalLight(0xffffff, 1.8);
    keyLight.position.set(2, 4, 3);
    keyLight.castShadow = true;
    keyLight.shadow.mapSize.width = 1024;
    keyLight.shadow.mapSize.height = 1024;
    keyLight.shadow.bias = -0.0005;
    scene.add(keyLight);

    const fillLight = new THREE.DirectionalLight(0x90caf9, 0.8);
    fillLight.position.set(-2, 2, 2);
    scene.add(fillLight);

    const rimLight = new THREE.DirectionalLight(0xff80ab, 0.9);
    rimLight.position.set(0, 3, -3);
    scene.add(rimLight);

    // 5. Floor & Grid
    const floor = new THREE.Mesh(new THREE.PlaneGeometry(10, 10), new THREE.ShadowMaterial({ opacity: 0.35 }));
    floor.rotation.x = -Math.PI / 2;
    floor.receiveShadow = true;
    scene.add(floor);

    const grid = new THREE.GridHelper(4, 16, 0xe91e63, 0x21262d);
    grid.position.y = 0.001;
    scene.add(grid);

    // 6. Resizing
    const updateSize = () => {
      if (!container || !renderer || !camera) return;
      const w = container.clientWidth || 800;
      const h = container.clientHeight || 600;
      if (w > 0 && h > 0) {
        camera.aspect = w / h;
        camera.updateProjectionMatrix();
        renderer.setSize(w, h);
      }
    };
    window.addEventListener('resize', updateSize);
    if (window.ResizeObserver) new ResizeObserver(updateSize).observe(container);
    setTimeout(updateSize, 100);
    setTimeout(updateSize, 500);

    // 7. Load GLB Human Model
    loadModel();

    // 8. Render loop
    function animate() {
      requestAnimationFrame(animate);
      if (controls) controls.update();
      if (renderer && scene && camera) renderer.render(scene, camera);
    }
    animate();
  }

  // ───────────────── Universal Humanoid Bone Aliases ─────────────────
  const BONE_ALIASES = {
    'Hips':          ['Hips', 'mixamorig:Hips', 'mixamorigHips', 'pelvis', 'Pelvis', 'hip', 'root', 'J_Bip_C_Hips'],
    'Spine':         ['Spine', 'mixamorig:Spine', 'mixamorigSpine', 'spine_01', 'spine', 'spine.001', 'J_Bip_C_Spine'],
    'Spine1':        ['Spine1', 'mixamorig:Spine1', 'mixamorigSpine1', 'spine_02', 'chest', 'spine.002', 'J_Bip_C_Chest'],
    'Spine2':        ['Spine2', 'mixamorig:Spine2', 'mixamorigSpine2', 'spine_03', 'upper_chest', 'spine.003', 'J_Bip_C_UpperChest'],
    'Neck':          ['Neck', 'mixamorig:Neck', 'mixamorigNeck', 'neck_01', 'neck', 'neck.001', 'J_Bip_C_Neck'],
    'Head':          ['Head', 'mixamorig:Head', 'mixamorigHead', 'head', 'J_Bip_C_Head'],

    'LeftShoulder':  ['LeftShoulder', 'mixamorig:LeftShoulder', 'mixamorigLeftShoulder', 'clavicle_l', 'shoulder.L', 'J_Bip_L_Shoulder'],
    'LeftArm':       ['LeftArm', 'mixamorig:LeftArm', 'mixamorigLeftArm', 'upperarm_l', 'upper_arm.L', 'arm_l', 'J_Bip_L_UpperArm'],
    'LeftForeArm':   ['LeftForeArm', 'mixamorig:LeftForeArm', 'mixamorigLeftForeArm', 'lowerarm_l', 'forearm.L', 'forearm_l', 'J_Bip_L_LowerArm'],
    'LeftHand':      ['LeftHand', 'mixamorig:LeftHand', 'mixamorigLeftHand', 'hand_l', 'hand.L', 'J_Bip_L_Hand'],

    'RightShoulder': ['RightShoulder', 'mixamorig:RightShoulder', 'mixamorigRightShoulder', 'clavicle_r', 'shoulder.R', 'J_Bip_R_Shoulder'],
    'RightArm':      ['RightArm', 'mixamorig:RightArm', 'mixamorigRightArm', 'upperarm_r', 'upper_arm.R', 'arm_r', 'J_Bip_R_UpperArm'],
    'RightForeArm':  ['RightForeArm', 'mixamorig:RightForeArm', 'mixamorigRightForeArm', 'lowerarm_r', 'forearm.R', 'forearm_r', 'J_Bip_R_LowerArm'],
    'RightHand':     ['RightHand', 'mixamorig:RightHand', 'mixamorigRightHand', 'hand_r', 'hand.R', 'J_Bip_R_Hand'],

    'LeftUpLeg':     ['LeftUpLeg', 'mixamorig:LeftUpLeg', 'mixamorigLeftUpLeg', 'thigh_l', 'thigh.L', 'upperleg_l', 'J_Bip_L_UpperLeg'],
    'LeftLeg':       ['LeftLeg', 'mixamorig:LeftLeg', 'mixamorigLeftLeg', 'calf_l', 'shin.L', 'lowerleg_l', 'J_Bip_L_LowerLeg'],
    'LeftFoot':      ['LeftFoot', 'mixamorig:LeftFoot', 'mixamorigLeftFoot', 'foot_l', 'foot.L', 'J_Bip_L_Foot'],
    'LeftToeBase':   ['LeftToeBase', 'mixamorig:LeftToeBase', 'mixamorigLeftToeBase', 'LeftToe_End', 'toe_l', 'toe.L', 'ball_l', 'J_Bip_L_ToeBase'],

    'RightUpLeg':    ['RightUpLeg', 'mixamorig:RightUpLeg', 'mixamorigRightUpLeg', 'thigh_r', 'thigh.R', 'upperleg_r', 'J_Bip_R_UpperLeg'],
    'RightLeg':      ['RightLeg', 'mixamorig:RightLeg', 'mixamorigRightLeg', 'calf_r', 'shin.R', 'lowerleg_r', 'J_Bip_R_LowerLeg'],
    'RightFoot':     ['RightFoot', 'mixamorig:RightFoot', 'mixamorigRightFoot', 'foot_r', 'foot.R', 'J_Bip_R_Foot'],
    'RightToeBase':  ['RightToeBase', 'mixamorig:RightToeBase', 'mixamorigRightToeBase', 'RightToe_End', 'toe_r', 'toe.R', 'ball_r', 'J_Bip_R_ToeBase'],
  };

  const REQUIRED_HUMANOID_BONES = [
    'Hips', 'Spine', 'Neck', 'Head',
    'LeftArm', 'LeftForeArm', 'LeftHand',
    'RightArm', 'RightForeArm', 'RightHand',
    'LeftUpLeg', 'LeftLeg', 'LeftFoot',
    'RightUpLeg', 'RightLeg', 'RightFoot'
  ];

  let latestRigReport = {
    passed: false,
    mappedCount: 0,
    totalCount: REQUIRED_HUMANOID_BONES.length,
    missingBones: [],
    matchedBones: {},
    rigType: 'Unknown'
  };

  function loadModel(customPath) {
    const loader = new THREE.GLTFLoader();
    const candidatePaths = customPath
      ? [customPath, 'assets/' + customPath, '/' + customPath]
      : [
          'assets/models/human_male.glb',
          'assets/assets/models/human_male.glb',
          '/assets/models/human_male.glb',
          'assets/models/man.glb',
          'assets/assets/models/man.glb',
          '/assets/models/man.glb',
        ];

    function tryLoad(index) {
      if (index >= candidatePaths.length) {
        console.error('human_3d_renderer: Failed to load model from candidate paths:', candidatePaths);
        return;
      }
      const path = candidatePaths[index];
      loader.load(
        path,
        (gltf) => {
          if (modelRoot && scene) scene.remove(modelRoot);
          Object.keys(bones).forEach(k => delete bones[k]);
          Object.keys(initialRotations).forEach(k => delete initialRotations[k]);
          Object.keys(initialPositions).forEach(k => delete initialPositions[k]);

          modelRoot = gltf.scene;

          // Auto-center and ground model
          const box = new THREE.Box3().setFromObject(modelRoot);
          const center = box.getCenter(new THREE.Vector3());
          modelRoot.position.x = -center.x;
          modelRoot.position.y = -box.min.y;
          modelRoot.position.z = -center.z;

          // Cache bones and initial rest transforms
          modelRoot.traverse((child) => {
            if (child.isMesh) {
              child.castShadow = true;
              child.receiveShadow = true;
              if (child.material) child.material.roughness = Math.max(child.material.roughness, 0.4);
            }
            if (child.isBone) {
              bones[child.name] = child;
              initialRotations[child.name] = child.rotation.clone();
              initialPositions[child.name] = child.position.clone();
            }
          });

          scene.add(modelRoot);

          // Check for custom rig profile file or use dynamic auto-calibration
          tryLoadRigProfile(path, (customProfile) => {
            if (customProfile) {
              applyRigProfile(customProfile);
              console.log(`[predd3d] 📄 Applied custom Rig Profile for: ${path}`);
            } else {
              calibrateModel();
              console.log(`[predd3d] ⚡ Used dynamic auto-calibration for: ${path}`);
            }
            validateModelRig();
            console.log(`[predd3d] Successfully loaded 3D Model: ${path} (${Object.keys(bones).length} bones)`);

            if (currentPose) applyPose(currentPose);
            else applyNeutralStance();
          });
        },
        undefined,
        (err) => {
          console.warn(`human_3d_renderer: Path ${path} failed, trying next...`);
          tryLoad(index + 1);
        }
      );
    }
    tryLoad(0);
  }

  function getBone(name) {
    if (bones[name]) return bones[name];
    const aliases = BONE_ALIASES[name] || [name];
    for (const a of aliases) { if (bones[a]) return bones[a]; }
    const lowerName = name.toLowerCase();
    for (const bName in bones) {
      if (bName.toLowerCase() === lowerName || bName.toLowerCase().endsWith(':' + lowerName)) return bones[bName];
    }
    return null;
  }

  function validateModelRig() {
    const missing = [];
    const matched = {};
    for (const b of REQUIRED_HUMANOID_BONES) {
      const bone = getBone(b);
      if (bone) matched[b] = bone.name;
      else missing.push(b);
    }

    let detectedType = 'Standard';
    const sampleNames = Object.values(matched);
    if (sampleNames.some(n => n.startsWith('mixamorig:')))                       detectedType = 'Mixamo';
    else if (sampleNames.some(n => n.includes('Wolf3D') || n === 'Hips'))        detectedType = 'ReadyPlayerMe / Clean';
    else if (sampleNames.some(n => n.includes('.L') || n.includes('.R')))        detectedType = 'Blender (Rigify)';
    else if (sampleNames.some(n => n.includes('_l') || n.includes('pelvis')))    detectedType = 'Unreal Engine';
    else if (sampleNames.some(n => n.startsWith('J_Bip_')))                      detectedType = 'VRM / VRoid';

    latestRigReport = {
      passed: missing.length === 0,
      mappedCount: REQUIRED_HUMANOID_BONES.length - missing.length,
      totalCount: REQUIRED_HUMANOID_BONES.length,
      missingBones: missing,
      matchedBones: matched,
      rigType: detectedType,
    };

    if (latestRigReport.passed) console.log(`[predd3d] ✅ RIG VERIFICATION PASSED: ${latestRigReport.mappedCount}/${latestRigReport.totalCount} (${detectedType})`);
    else console.warn(`[predd3d] ⚠️ RIG INCOMPLETE: ${missing.length} missing bones:`, missing);
    return latestRigReport;
  }

  /**
   * Universal Kinematic Calibration:
   * Dynamically probes every joint axis (X, Y, Z) with a test rotation and measures
   * the resulting world-space displacement vector of the downstream limb.
   * This discovers the exact flexion and abduction axes and signs for ANY humanoid model.
   */
  function calibrateModel() {
    if (!modelRoot) return;

    // 0. Auto-Facing (+Z Camera)
    const lFoot = getBone('LeftFoot');
    const lToe  = getBone('LeftToeBase');
    if (lFoot && lToe) {
      const footPos = new THREE.Vector3(); lFoot.getWorldPosition(footPos);
      const toePos  = new THREE.Vector3(); lToe.getWorldPosition(toePos);
      modelRoot.rotation.y = (toePos.z < footPos.z) ? Math.PI : 0;
    }
    modelRoot.updateMatrixWorld(true);

    const DELTA = 0.15; // probe test rotation in radians (~8.6 deg)

    function probeAxis(bone, downstream, axis) {
      if (!bone || !downstream) return new THREE.Vector3();
      const before = new THREE.Vector3();
      downstream.getWorldPosition(before);
      bone.rotation[axis] += DELTA;
      modelRoot.updateMatrixWorld(true);
      const after = new THREE.Vector3();
      downstream.getWorldPosition(after);
      bone.rotation[axis] -= DELTA;
      modelRoot.updateMatrixWorld(true);
      return after.sub(before);
    }

    // 1. Left Arm (Abduction & Flexion & Rest Hang)
    const lArm  = getBone('LeftArm');
    const lHand = getBone('LeftHand') || getBone('LeftForeArm');
    if (lArm && lHand) {
      const pX = probeAxis(lArm, lHand, 'x');
      const pY = probeAxis(lArm, lHand, 'y');
      const pZ = probeAxis(lArm, lHand, 'z');
      const map = { x: pX, y: pY, z: pZ };

      // Flexion: local axis that produces greatest sagittal motion (|dz|)
      let flexAxis = 'x'; let maxDz = 0;
      ['x', 'y', 'z'].forEach(ax => {
        if (Math.abs(map[ax].z) > maxDz) { maxDz = Math.abs(map[ax].z); flexAxis = ax; }
      });
      const flexSign = map[flexAxis].z > 0 ? 1 : -1;

      // Abduction: local axis (other than flexion) that produces greatest frontal motion (|dx| or |dy|)
      let abdAxis = 'z'; let maxFrontal = 0;
      ['x', 'y', 'z'].forEach(ax => {
        if (ax === flexAxis) return;
        const f = Math.sqrt(map[ax].x * map[ax].x + map[ax].y * map[ax].y);
        if (f > maxFrontal) { maxFrontal = f; abdAxis = ax; }
      });
      // dy > 0 means positive rotation raises the arm (abduction)
      const abdSign = map[abdAxis].y > 0 ? 1 : -1;

      // Measure rest pose elevation angle from vertical straight-down
      const armPos = new THREE.Vector3(); lArm.getWorldPosition(armPos);
      const handPos = new THREE.Vector3(); lHand.getWorldPosition(handPos);
      const dir = handPos.sub(armPos);
      const restAngle = Math.atan2(Math.abs(dir.x), Math.max(-dir.y, 0.001));
      const targetHang = deg2rad(10); // natural relaxed human arm hang ~10 deg
      const hangDrop = Math.max(0, restAngle - targetHang);

      cal.lArm = { flexAxis, flexSign, abdAxis, abdSign, hangDrop };
    }

    // 2. Right Arm (Abduction & Flexion & Rest Hang)
    const rArm  = getBone('RightArm');
    const rHand = getBone('RightHand') || getBone('RightForeArm');
    if (rArm && rHand) {
      const pX = probeAxis(rArm, rHand, 'x');
      const pY = probeAxis(rArm, rHand, 'y');
      const pZ = probeAxis(rArm, rHand, 'z');
      const map = { x: pX, y: pY, z: pZ };

      let flexAxis = 'x'; let maxDz = 0;
      ['x', 'y', 'z'].forEach(ax => {
        if (Math.abs(map[ax].z) > maxDz) { maxDz = Math.abs(map[ax].z); flexAxis = ax; }
      });
      const flexSign = map[flexAxis].z > 0 ? 1 : -1;

      let abdAxis = 'z'; let maxFrontal = 0;
      ['x', 'y', 'z'].forEach(ax => {
        if (ax === flexAxis) return;
        const f = Math.sqrt(map[ax].x * map[ax].x + map[ax].y * map[ax].y);
        if (f > maxFrontal) { maxFrontal = f; abdAxis = ax; }
      });
      const abdSign = map[abdAxis].y > 0 ? 1 : -1;

      const armPos = new THREE.Vector3(); rArm.getWorldPosition(armPos);
      const handPos = new THREE.Vector3(); rHand.getWorldPosition(handPos);
      const dir = handPos.sub(armPos);
      const restAngle = Math.atan2(Math.abs(dir.x), Math.max(-dir.y, 0.001));
      const targetHang = deg2rad(10);
      const hangDrop = Math.max(0, restAngle - targetHang);

      cal.rArm = { flexAxis, flexSign, abdAxis, abdSign, hangDrop };
    }

    // 3. Elbows (Flexion)
    const lForeArm = getBone('LeftForeArm');
    if (lForeArm && lHand) {
      const pX = probeAxis(lForeArm, lHand, 'x');
      const pY = probeAxis(lForeArm, lHand, 'y');
      const pZ = probeAxis(lForeArm, lHand, 'z');
      const map = { x: pX, y: pY, z: pZ };
      let axis = 'x'; let max = 0;
      ['x', 'y', 'z'].forEach(ax => {
        const mag = Math.sqrt(map[ax].y * map[ax].y + map[ax].z * map[ax].z);
        if (mag > max) { max = mag; axis = ax; }
      });
      // Bending elbow brings hand up/forward
      const sign = (map[axis].z > 0 || map[axis].y > 0) ? 1 : -1;
      cal.lElbow = { axis, sign };
    }

    const rForeArm = getBone('RightForeArm');
    if (rForeArm && rHand) {
      const pX = probeAxis(rForeArm, rHand, 'x');
      const pY = probeAxis(rForeArm, rHand, 'y');
      const pZ = probeAxis(rForeArm, rHand, 'z');
      const map = { x: pX, y: pY, z: pZ };
      let axis = 'x'; let max = 0;
      ['x', 'y', 'z'].forEach(ax => {
        const mag = Math.sqrt(map[ax].y * map[ax].y + map[ax].z * map[ax].z);
        if (mag > max) { max = mag; axis = ax; }
      });
      const sign = (map[axis].z > 0 || map[axis].y > 0) ? 1 : -1;
      cal.rElbow = { axis, sign };
    }

    // 4. Hips & Thighs
    const lUpLeg = getBone('LeftUpLeg');
    const lLeg   = getBone('LeftLeg');
    if (lUpLeg && lLeg) {
      const pX = probeAxis(lUpLeg, lLeg, 'x');
      const pY = probeAxis(lUpLeg, lLeg, 'y');
      const pZ = probeAxis(lUpLeg, lLeg, 'z');
      const map = { x: pX, y: pY, z: pZ };
      let flexAxis = 'x'; let maxDz = 0;
      ['x', 'y', 'z'].forEach(ax => {
        if (Math.abs(map[ax].z) > maxDz) { maxDz = Math.abs(map[ax].z); flexAxis = ax; }
      });
      const flexSign = map[flexAxis].z > 0 ? 1 : -1;

      let abdAxis = 'z'; let maxDx = 0;
      ['x', 'y', 'z'].forEach(ax => {
        if (ax === flexAxis) return;
        if (Math.abs(map[ax].x) > maxDx) { maxDx = Math.abs(map[ax].x); abdAxis = ax; }
      });
      // Left leg abduction moves thigh toward screen right / model left (+X)
      const abdSign = map[abdAxis].x > 0 ? 1 : -1;
      cal.lHip = { flexAxis, flexSign, abdAxis, abdSign };
    }

    const rUpLeg = getBone('RightUpLeg');
    const rLeg   = getBone('RightLeg');
    if (rUpLeg && rLeg) {
      const pX = probeAxis(rUpLeg, rLeg, 'x');
      const pY = probeAxis(rUpLeg, rLeg, 'y');
      const pZ = probeAxis(rUpLeg, rLeg, 'z');
      const map = { x: pX, y: pY, z: pZ };
      let flexAxis = 'x'; let maxDz = 0;
      ['x', 'y', 'z'].forEach(ax => {
        if (Math.abs(map[ax].z) > maxDz) { maxDz = Math.abs(map[ax].z); flexAxis = ax; }
      });
      const flexSign = map[flexAxis].z > 0 ? 1 : -1;

      let abdAxis = 'z'; let maxDx = 0;
      ['x', 'y', 'z'].forEach(ax => {
        if (ax === flexAxis) return;
        if (Math.abs(map[ax].x) > maxDx) { maxDx = Math.abs(map[ax].x); abdAxis = ax; }
      });
      // Right leg abduction moves thigh toward screen left / model right (-X)
      const abdSign = map[abdAxis].x < 0 ? 1 : -1;
      cal.rHip = { flexAxis, flexSign, abdAxis, abdSign };
    }

    // 5. Knees
    if (lLeg && lFoot) {
      const pX = probeAxis(lLeg, lFoot, 'x');
      const pY = probeAxis(lLeg, lFoot, 'y');
      const pZ = probeAxis(lLeg, lFoot, 'z');
      const map = { x: pX, y: pY, z: pZ };
      let axis = 'x'; let max = 0;
      ['x', 'y', 'z'].forEach(ax => {
        if (Math.abs(map[ax].z) > max) { max = Math.abs(map[ax].z); axis = ax; }
      });
      // Bending knee moves foot backward (-Z)
      const sign = map[axis].z < 0 ? 1 : -1;
      cal.lKnee = { axis, sign };
    }

    const rFoot = getBone('RightFoot');
    if (rLeg && rFoot) {
      const pX = probeAxis(rLeg, rFoot, 'x');
      const pY = probeAxis(rLeg, rFoot, 'y');
      const pZ = probeAxis(rLeg, rFoot, 'z');
      const map = { x: pX, y: pY, z: pZ };
      let axis = 'x'; let max = 0;
      ['x', 'y', 'z'].forEach(ax => {
        if (Math.abs(map[ax].z) > max) { max = Math.abs(map[ax].z); axis = ax; }
      });
      const sign = map[axis].z < 0 ? 1 : -1;
      cal.rKnee = { axis, sign };
    }

    // 6. Ankles
    if (lFoot && lToe) {
      const pX = probeAxis(lFoot, lToe, 'x');
      const pZ = probeAxis(lFoot, lToe, 'z');
      const axis = Math.abs(pX.y) > Math.abs(pZ.y) ? 'x' : 'z';
      const sign = (axis === 'x' ? pX.y : pZ.y) > 0 ? 1 : -1;
      cal.lAnkle = { axis, sign };
    }
    const rToe = getBone('RightToeBase');
    if (rFoot && rToe) {
      const pX = probeAxis(rFoot, rToe, 'x');
      const pZ = probeAxis(rFoot, rToe, 'z');
      const axis = Math.abs(pX.y) > Math.abs(pZ.y) ? 'x' : 'z';
      const sign = (axis === 'x' ? pX.y : pZ.y) > 0 ? 1 : -1;
      cal.rAnkle = { axis, sign };
    }

    console.log('[predd3d] Universal Kinematic Auto-Calibration Complete:', JSON.stringify(cal));
  }

  function tryLoadRigProfile(modelPath, callback) {
    const jsonPath = modelPath.replace(/\.glb$/i, '_rig.json');
    const candidates = [
      jsonPath,
      'assets/' + jsonPath,
      '/' + jsonPath,
      jsonPath.replace(/^assets\//, ''),
    ];

    function tryFetch(i) {
      if (i >= candidates.length) {
        callback(null);
        return;
      }
      fetch(candidates[i])
        .then(res => {
          if (res.ok) return res.json();
          throw new Error('Not found');
        })
        .then(profile => {
          callback(profile);
        })
        .catch(() => {
          tryFetch(i + 1);
        });
    }
    tryFetch(0);
  }

  function applyRigProfile(profile) {
    if (!profile) return;

    // 1. Custom bone aliases mapping
    if (profile.boneNameMapping) {
      for (const [canonical, actualName] of Object.entries(profile.boneNameMapping)) {
        if (!BONE_ALIASES[canonical]) BONE_ALIASES[canonical] = [];
        if (!BONE_ALIASES[canonical].includes(actualName)) {
          BONE_ALIASES[canonical].unshift(actualName);
        }
      }
    }

    // 2. Model orientation
    if (profile.modelOrientation && modelRoot) {
      const rotY = profile.modelOrientation.rotationYOffsetDeg || 0;
      modelRoot.rotation.y = deg2rad(rotY);
      modelRoot.updateMatrixWorld(true);
    }

    // 3. Kinematics calibration
    if (profile.kinematics) {
      const k = profile.kinematics;
      if (k.leftArm) {
        const restDeg = k.leftArm.restElevationDeg !== undefined ? k.leftArm.restElevationDeg : 80;
        const targetDeg = k.leftArm.targetNeutralHangDeg !== undefined ? k.leftArm.targetNeutralHangDeg : 10;
        cal.lArm = {
          flexAxis: k.leftArm.flexionAxis || k.leftArm.flexAxis || 'x',
          flexSign: k.leftArm.flexionSign !== undefined ? k.leftArm.flexionSign : (k.leftArm.flexSign || 1),
          abdAxis: k.leftArm.abductionAxis || k.leftArm.abdAxis || 'z',
          abdSign: k.leftArm.abductionSign !== undefined ? k.leftArm.abductionSign : (k.leftArm.abdSign || -1),
          hangDrop: deg2rad(Math.max(0, restDeg - targetDeg)),
        };
      }
      if (k.rightArm) {
        const restDeg = k.rightArm.restElevationDeg !== undefined ? k.rightArm.restElevationDeg : 80;
        const targetDeg = k.rightArm.targetNeutralHangDeg !== undefined ? k.rightArm.targetNeutralHangDeg : 10;
        cal.rArm = {
          flexAxis: k.rightArm.flexionAxis || k.rightArm.flexAxis || 'x',
          flexSign: k.rightArm.flexionSign !== undefined ? k.rightArm.flexionSign : (k.rightArm.flexSign || -1),
          abdAxis: k.rightArm.abductionAxis || k.rightArm.abdAxis || 'z',
          abdSign: k.rightArm.abductionSign !== undefined ? k.rightArm.abductionSign : (k.rightArm.abdSign || -1),
          hangDrop: deg2rad(Math.max(0, restDeg - targetDeg)),
        };
      }
      if (k.leftElbow) cal.lElbow = { axis: k.leftElbow.axis || 'x', sign: k.leftElbow.sign !== undefined ? k.leftElbow.sign : 1 };
      if (k.rightElbow) cal.rElbow = { axis: k.rightElbow.axis || 'x', sign: k.rightElbow.sign !== undefined ? k.rightElbow.sign : -1 };
      if (k.leftHip) cal.lHip = { flexAxis: k.leftHip.flexionAxis || 'x', flexSign: k.leftHip.flexionSign || 1, abdAxis: k.leftHip.abductionAxis || 'z', abdSign: k.leftHip.abductionSign || 1 };
      if (k.rightHip) cal.rHip = { flexAxis: k.rightHip.flexionAxis || 'x', flexSign: k.rightHip.flexionSign || 1, abdAxis: k.rightHip.abductionAxis || 'z', abdSign: k.rightHip.abductionSign || -1 };
      if (k.leftKnee) cal.lKnee = { axis: k.leftKnee.axis || 'x', sign: k.leftKnee.sign !== undefined ? k.leftKnee.sign : -1 };
      if (k.rightKnee) cal.rKnee = { axis: k.rightKnee.axis || 'x', sign: k.rightKnee.sign !== undefined ? k.rightKnee.sign : -1 };
      if (k.leftAnkle) cal.lAnkle = { axis: k.leftAnkle.axis || 'x', sign: k.leftAnkle.sign !== undefined ? k.leftAnkle.sign : 1 };
      if (k.rightAnkle) cal.rAnkle = { axis: k.rightAnkle.axis || 'x', sign: k.rightAnkle.sign !== undefined ? k.rightAnkle.sign : 1 };
    }
  }

  function resetBones() {
    for (const name in bones) {
      if (initialRotations[name]) bones[name].rotation.copy(initialRotations[name]);
      if (initialPositions[name]) bones[name].position.copy(initialPositions[name]);
    }
  }

  /**
   * applyNeutralStance()
   * Relaxes the model into a natural anatomical hang, whether rest pose was T-pose or A-pose.
   */
  function applyNeutralStance() {
    resetBones();
    const lArm = getBone('LeftArm');
    if (lArm && initialRotations[lArm.name] && cal.lArm) {
      lArm.rotation.copy(initialRotations[lArm.name]);
      lArm.rotation[cal.lArm.abdAxis] -= cal.lArm.abdSign * cal.lArm.hangDrop;
    }
    const rArm = getBone('RightArm');
    if (rArm && initialRotations[rArm.name] && cal.rArm) {
      rArm.rotation.copy(initialRotations[rArm.name]);
      rArm.rotation[cal.rArm.abdAxis] -= cal.rArm.abdSign * cal.rArm.hangDrop;
    }
  }

  /**
   * applyPose()
   * Maps Flutter HumanPose anatomical angles to 3D skeleton using auto-calibrated axes.
   */
  function applyPose(pose) {
    if (!pose) return;
    currentPose = pose;
    if (!modelRoot || Object.keys(bones).length === 0) return;

    resetBones();

    // ── 0. HIPS / PELVIS TRANSLATION (GROUND RETENTION FOR SQUATS) ──
    const lLegData = pose.leftLeg  || {};
    const rLegData = pose.rightLeg || {};
    const hips = getBone('Hips');
    if (hips && initialPositions[hips.name]) {
      const initPos = initialPositions[hips.name];
      const maxKnee = Math.max(lLegData.kneeFlexion || 0, rLegData.kneeFlexion || 0);
      const kneeRad = deg2rad(Math.min(maxKnee, 120));
      const drop     = (1.0 - Math.cos(kneeRad * 0.85)) * 0.48;
      const pushBack = Math.sin(kneeRad * 0.6) * 0.14;
      hips.position.y = initPos.y - drop;
      hips.position.z = initPos.z + pushBack;
    }

    // ── 1. SPINE & NECK ──
    const spineData = pose.spine || {};
    const spine = getBone('Spine');
    if (spine && initialRotations[spine.name]) {
      const init = initialRotations[spine.name];
      spine.rotation.x = init.x + deg2rad(spineData.lowerFlexion     || 0);
      spine.rotation.z = init.z - deg2rad(spineData.lowerLateralBend || 0);
      spine.rotation.y = init.y + deg2rad(spineData.lowerRotation    || 0);
    }
    const spine1 = getBone('Spine1') || getBone('Spine2');
    if (spine1 && initialRotations[spine1.name]) {
      const init = initialRotations[spine1.name];
      spine1.rotation.x = init.x + deg2rad(spineData.midFlexion      || 0) * 0.6;
      spine1.rotation.z = init.z - deg2rad(spineData.midLateralBend  || 0) * 0.6;
      spine1.rotation.y = init.y + deg2rad(spineData.midRotation     || 0) * 0.6;
    }
    const neck = getBone('Neck') || getBone('Head');
    if (neck && initialRotations[neck.name]) {
      const init = initialRotations[neck.name];
      neck.rotation.x = init.x + deg2rad(spineData.neckFlexion      || 0);
      neck.rotation.z = init.z - deg2rad(spineData.neckLateralBend  || 0);
      neck.rotation.y = init.y + deg2rad(spineData.neckRotation     || 0);
    }

    // ── 2. LEFT ARM ──
    const lArmData = pose.leftArm || {};
    const lArm = getBone('LeftArm');
    if (lArm && initialRotations[lArm.name] && cal.lArm) {
      lArm.rotation.copy(initialRotations[lArm.name]);
      const abdRad  = deg2rad(lArmData.shoulderAbduction || 0);
      const flexRad = deg2rad(lArmData.shoulderFlexion   || 0);
      const rotRad  = deg2rad(lArmData.shoulderRotation  || 0);

      // Abduction: start from rest, drop by hangDrop (natural hang), then elevate by abdRad
      lArm.rotation[cal.lArm.abdAxis] += cal.lArm.abdSign * (abdRad - cal.lArm.hangDrop);
      lArm.rotation[cal.lArm.flexAxis] += cal.lArm.flexSign * flexRad;
      lArm.rotation.y += rotRad;
    }

    const lForeArm = getBone('LeftForeArm');
    if (lForeArm && initialRotations[lForeArm.name] && cal.lElbow) {
      lForeArm.rotation.copy(initialRotations[lForeArm.name]);
      const elbowRad = deg2rad(lArmData.elbowFlexion || 0);
      const pronRad  = deg2rad(lArmData.forearmRotation || 0);
      lForeArm.rotation[cal.lElbow.axis] += cal.lElbow.sign * elbowRad;
      lForeArm.rotation.y += pronRad;
    }

    const lHand = getBone('LeftHand');
    if (lHand && initialRotations[lHand.name]) {
      const init = initialRotations[lHand.name];
      const hd = lArmData.hand || {};
      lHand.rotation.x = init.x - deg2rad(hd.wristFlexion   || 0);
      lHand.rotation.z = init.z + deg2rad(hd.wristDeviation || 0);
      applyFingers('Left', hd);
    }

    // ── 3. RIGHT ARM ──
    const rArmData = pose.rightArm || {};
    const rArm = getBone('RightArm');
    if (rArm && initialRotations[rArm.name] && cal.rArm) {
      rArm.rotation.copy(initialRotations[rArm.name]);
      const abdRad  = deg2rad(rArmData.shoulderAbduction || 0);
      const flexRad = deg2rad(rArmData.shoulderFlexion   || 0);
      const rotRad  = deg2rad(rArmData.shoulderRotation  || 0);

      rArm.rotation[cal.rArm.abdAxis] += cal.rArm.abdSign * (abdRad - cal.rArm.hangDrop);
      rArm.rotation[cal.rArm.flexAxis] += cal.rArm.flexSign * flexRad;
      rArm.rotation.y -= rotRad;
    }

    const rForeArm = getBone('RightForeArm');
    if (rForeArm && initialRotations[rForeArm.name] && cal.rElbow) {
      rForeArm.rotation.copy(initialRotations[rForeArm.name]);
      const elbowRad = deg2rad(rArmData.elbowFlexion || 0);
      const pronRad  = deg2rad(rArmData.forearmRotation || 0);
      rForeArm.rotation[cal.rElbow.axis] += cal.rElbow.sign * elbowRad;
      rForeArm.rotation.y -= pronRad;
    }

    const rHand = getBone('RightHand');
    if (rHand && initialRotations[rHand.name]) {
      const init = initialRotations[rHand.name];
      const hd = rArmData.hand || {};
      rHand.rotation.x = init.x + deg2rad(hd.wristFlexion   || 0);
      rHand.rotation.z = init.z - deg2rad(hd.wristDeviation || 0);
      applyFingers('Right', hd);
    }

    // ── 4. LEFT LEG ──
    const lUpLeg = getBone('LeftUpLeg');
    if (lUpLeg && initialRotations[lUpLeg.name] && cal.lHip) {
      lUpLeg.rotation.copy(initialRotations[lUpLeg.name]);
      const hipFlexRad = deg2rad(lLegData.hipFlexion   || 0);
      const hipAbdRad  = deg2rad(lLegData.hipAbduction || 0);
      const hipRotRad  = deg2rad(lLegData.hipRotation  || 0);
      lUpLeg.rotation[cal.lHip.flexAxis] += cal.lHip.flexSign * hipFlexRad;
      lUpLeg.rotation[cal.lHip.abdAxis]  += cal.lHip.abdSign  * hipAbdRad;
      lUpLeg.rotation.y += hipRotRad;
    }

    const lLeg = getBone('LeftLeg');
    if (lLeg && initialRotations[lLeg.name] && cal.lKnee) {
      lLeg.rotation.copy(initialRotations[lLeg.name]);
      const kneeRad = deg2rad(lLegData.kneeFlexion || 0);
      lLeg.rotation[cal.lKnee.axis] += cal.lKnee.sign * kneeRad;
    }

    const lFootB = getBone('LeftFoot');
    if (lFootB && initialRotations[lFootB.name] && cal.lAnkle) {
      lFootB.rotation.copy(initialRotations[lFootB.name]);
      const ankleRad = deg2rad(lLegData.ankleFlexion || 0);
      lFootB.rotation[cal.lAnkle.axis] += cal.lAnkle.sign * ankleRad;
      lFootB.rotation.z += deg2rad(lLegData.footRotation || 0);
    }

    // ── 5. RIGHT LEG ──
    const rUpLeg = getBone('RightUpLeg');
    if (rUpLeg && initialRotations[rUpLeg.name] && cal.rHip) {
      rUpLeg.rotation.copy(initialRotations[rUpLeg.name]);
      const hipFlexRad = deg2rad(rLegData.hipFlexion   || 0);
      const hipAbdRad  = deg2rad(rLegData.hipAbduction || 0);
      const hipRotRad  = deg2rad(rLegData.hipRotation  || 0);
      rUpLeg.rotation[cal.rHip.flexAxis] += cal.rHip.flexSign * hipFlexRad;
      rUpLeg.rotation[cal.rHip.abdAxis]  += cal.rHip.abdSign  * hipAbdRad;
      rUpLeg.rotation.y -= hipRotRad;
    }

    const rLeg = getBone('RightLeg');
    if (rLeg && initialRotations[rLeg.name] && cal.rKnee) {
      rLeg.rotation.copy(initialRotations[rLeg.name]);
      const kneeRad = deg2rad(rLegData.kneeFlexion || 0);
      rLeg.rotation[cal.rKnee.axis] += cal.rKnee.sign * kneeRad;
    }

    const rFootB = getBone('RightFoot');
    if (rFootB && initialRotations[rFootB.name] && cal.rAnkle) {
      rFootB.rotation.copy(initialRotations[rFootB.name]);
      const ankleRad = deg2rad(rLegData.ankleFlexion || 0);
      rFootB.rotation[cal.rAnkle.axis] += cal.rAnkle.sign * ankleRad;
      rFootB.rotation.z -= deg2rad(rLegData.footRotation || 0);
    }
  }

  function applyFingers(side, handData) {
    const fingerNames = ['Thumb', 'Index', 'Middle', 'Ring', 'Pinky'];
    for (const fName of fingerNames) {
      const fData = handData[fName.toLowerCase()];
      if (!fData) continue;
      const mcp = fData.mcpFlexion || 0;
      const pip = fData.pipFlexion || 0;
      const dip = fData.dipFlexion || 0;
      const b1 = getBone(`${side}Hand${fName}1`) || getBone(`${side}Hand${fName}`);
      if (b1 && initialRotations[b1.name]) b1.rotation.z = initialRotations[b1.name].z + (side === 'Left' ? -1 : 1) * deg2rad(mcp);
      const b2 = getBone(`${side}Hand${fName}2`);
      if (b2 && initialRotations[b2.name]) b2.rotation.z = initialRotations[b2.name].z + (side === 'Left' ? -1 : 1) * deg2rad(pip);
      const b3 = getBone(`${side}Hand${fName}3`);
      if (b3 && initialRotations[b3.name]) b3.rotation.z = initialRotations[b3.name].z + (side === 'Left' ? -1 : 1) * deg2rad(dip);
    }
  }

  // ─────────────── Global API exposed to Flutter ───────────────
  window.initHuman3DViewer = init;

  window.loadCustom3DModel = function (modelUrl) {
    console.log('[predd3d] Switching 3D model to:', modelUrl);
    loadModel(modelUrl);
  };

  window.getRigReport = function () { return JSON.stringify(latestRigReport); };
  window.validateModelRig = function () { return JSON.stringify(validateModelRig()); };

  window.applyRigProfile = function (profileJson) {
    let p = profileJson;
    if (typeof profileJson === 'string') {
      try { p = JSON.parse(profileJson); } catch (e) {
        console.error('human_3d_renderer: Invalid profile JSON', e);
        return;
      }
    }
    applyRigProfile(p);
    validateModelRig();
    if (currentPose) applyPose(currentPose);
    else applyNeutralStance();
    console.log('[predd3d] Applied custom Rig Profile dynamically via API');
  };

  window.getCurrentRigProfile = function () {
    return JSON.stringify({
      metadata: {
        rigType: latestRigReport.rigType,
        mappedBonesCount: latestRigReport.mappedCount,
        instructions: 'Edit this profile to fine-tune axes and signs. AI can also directly adjust these fields.',
      },
      modelOrientation: {
        rotationYOffsetDeg: modelRoot ? rad2deg(modelRoot.rotation.y) : 0,
      },
      boneNameMapping: latestRigReport.matchedBones,
      kinematics: {
        leftArm: {
          abductionAxis: cal.lArm ? cal.lArm.abdAxis : 'x',
          abductionSign: cal.lArm ? cal.lArm.abdSign : -1,
          flexionAxis: cal.lArm ? cal.lArm.flexAxis : 'z',
          flexionSign: cal.lArm ? cal.lArm.flexSign : 1,
          hangDropDeg: cal.lArm ? rad2deg(cal.lArm.hangDrop) : 0,
        },
        rightArm: {
          abductionAxis: cal.rArm ? cal.rArm.abdAxis : 'x',
          abductionSign: cal.rArm ? cal.rArm.abdSign : -1,
          flexionAxis: cal.rArm ? cal.rArm.flexAxis : 'z',
          flexionSign: cal.rArm ? cal.rArm.flexSign : -1,
          hangDropDeg: cal.rArm ? rad2deg(cal.rArm.hangDrop) : 0,
        },
        leftElbow: cal.lElbow,
        rightElbow: cal.rElbow,
        leftHip: cal.lHip,
        rightHip: cal.rHip,
        leftKnee: cal.lKnee,
        rightKnee: cal.rKnee,
        leftAnkle: cal.lAnkle,
        rightAnkle: cal.rAnkle,
      }
    }, null, 2);
  };

  window.updateHumanPose = function (poseData) {
    let p = poseData;
    if (typeof poseData === 'string') {
      try {
        p = JSON.parse(poseData);
      } catch (e) {
        console.error('human_3d_renderer: JSON parse error', e);
        return;
      }
    }
    applyPose(p);
  };

  window.set3DAutoRotate = function (enable) {
    isAutoRotate = !!enable;
    if (controls) controls.autoRotate = isAutoRotate;
  };

  window.reset3DCamera = function () {
    if (controls && camera) {
      camera.position.set(0, 1.3, 2.6);
      controls.target.set(0, 1.0, 0);
      controls.update();
    }
  };
})();
