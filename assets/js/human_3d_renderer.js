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
  const initialQuaternions = {};
  const initialPositions = {};
  const restParentWorldQuats = {};
  let restFootYs = {};
  let restModelRootPos = new THREE.Vector3();
  let isAutoRotate = false;
  let currentPose = null;
  let programmaticRigProfile = null;
  let activeLoadToken = 0;

  const deg2rad = (deg) => (deg * Math.PI) / 180.0;
  const rad2deg = (rad) => (rad * 180.0) / Math.PI;

  const DEFAULT_CAM_POS = { x: 0, y: 1.35, z: 3.45 };
  const DEFAULT_CAM_TARGET = { x: 0, y: 1.05, z: 0 };

  // Universal kinematic calibration dictionary
  let cal = {
    lArm: { flexAxis: 'z', flexSign: 1, abdAxis: 'x', abdSign: -1, hangDrop: 0 },
    rArm: { flexAxis: 'z', flexSign: -1, abdAxis: 'x', abdSign: -1, hangDrop: 0 },
    lElbow: { axis: 'z', sign: 1 },
    rElbow: { axis: 'z', sign: -1 },
    lHip: { flexAxis: 'x', flexSign: -1, abdAxis: 'z', abdSign: 1 },
    rHip: { flexAxis: 'x', flexSign: -1, abdAxis: 'z', abdSign: -1 },
    lKnee: { axis: 'x', sign: -1 },
    rKnee: { axis: 'x', sign: -1 },
    lAnkle: { axis: 'x', sign: 1 },
    rAnkle: { axis: 'x', sign: 1 },
    lFingers: { axis: 'x', sign: 1 },
    rFingers: { axis: 'x', sign: 1 },
    lThumb: { axis: 'z', sign: -1 },
    rThumb: { axis: 'z', sign: 1 },
  };

  function isFlutterWebRuntime() {
    return (
      typeof window._flutter !== 'undefined' ||
      !!document.querySelector('script[src*="flutter"]')
    );
  }

  function resolveAssetCandidates(rawPath) {
    if (!rawPath) return [];
    const list = [];
    const isFlutter = isFlutterWebRuntime();
    if (isFlutter && rawPath.startsWith('assets/') && !rawPath.startsWith('assets/assets/')) {
      list.push('assets/' + rawPath);
    }
    list.push(rawPath);
    if (!rawPath.startsWith('assets/')) {
      list.push('assets/' + rawPath);
    } else if (!list.includes('assets/' + rawPath)) {
      list.push('assets/' + rawPath);
    }
    list.push('/' + rawPath.replace(/^\/+/, ''));
    return [...new Set(list)];
  }

  let currentContainer = null;

  function init(containerOrId, initialModelPath) {
    if (typeof THREE === 'undefined' || typeof THREE.GLTFLoader === 'undefined' || typeof THREE.OrbitControls === 'undefined') {
      console.log('human_3d_renderer: Waiting for THREE.js libraries to load...');
      setTimeout(() => init(containerOrId, initialModelPath), 100);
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
      setTimeout(() => init(containerOrId, initialModelPath), 150);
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
      controls.target.set(DEFAULT_CAM_TARGET.x, DEFAULT_CAM_TARGET.y, DEFAULT_CAM_TARGET.z);
      controls.minDistance = 0.8;
      controls.maxDistance = 6.5;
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

      if (initialModelPath) {
        loadModel(initialModelPath);
      } else if (currentPose) {
        applyPose(currentPose);
      } else {
        applyNeutralStance();
      }

      console.log('human_3d_renderer: Hot restart handled - re-attached 3D canvas successfully!');
      return;
    }

    currentContainer = container;

    // 1. Scene & Camera
    scene = new THREE.Scene();
    const width = container.clientWidth || 800;
    const height = container.clientHeight || 600;

    camera = new THREE.PerspectiveCamera(40, width / height, 0.1, 50);
    camera.position.set(DEFAULT_CAM_POS.x, DEFAULT_CAM_POS.y, DEFAULT_CAM_POS.z);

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
    controls.target.set(DEFAULT_CAM_TARGET.x, DEFAULT_CAM_TARGET.y, DEFAULT_CAM_TARGET.z);
    controls.minDistance = 0.8;
    controls.maxDistance = 6.5;
    controls.maxPolarAngle = Math.PI / 2 + 0.15;
    controls.autoRotate = isAutoRotate;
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
    loadModel(initialModelPath);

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

  function cacheRestWorldTransforms() {
    if (!modelRoot) return;
    resetBones();
    modelRoot.position.copy(restModelRootPos);
    modelRoot.updateMatrixWorld(true);

    Object.keys(restParentWorldQuats).forEach(k => delete restParentWorldQuats[k]);
    for (const name in bones) {
      const b = bones[name];
      const q = new THREE.Quaternion();
      if (b.parent) b.parent.getWorldQuaternion(q);
      restParentWorldQuats[name] = q;
    }

    restFootYs = {};
    for (const key of ['LeftFoot', 'RightFoot', 'LeftToeBase', 'RightToeBase']) {
      const b = getBone(key);
      if (b) {
        const v = new THREE.Vector3();
        b.getWorldPosition(v);
        restFootYs[key] = v.y;
      }
    }
  }

  function loadModel(customPath) {
    const loadToken = ++activeLoadToken;
    const loader = new THREE.GLTFLoader();
    const candidatePaths = customPath
      ? resolveAssetCandidates(customPath)
      : [
          ...resolveAssetCandidates('assets/models/human_male.glb'),
          ...resolveAssetCandidates('assets/models/man.glb'),
        ];

    function tryLoad(index) {
      if (loadToken !== activeLoadToken) return;
      if (index >= candidatePaths.length) {
        console.error('human_3d_renderer: Failed to load model from candidate paths:', candidatePaths);
        return;
      }
      const path = candidatePaths[index];
      loader.load(
        path,
        (gltf) => {
          if (loadToken !== activeLoadToken) return;
          if (modelRoot && scene) scene.remove(modelRoot);
          Object.keys(bones).forEach(k => delete bones[k]);
          Object.keys(initialRotations).forEach(k => delete initialRotations[k]);
          Object.keys(initialQuaternions).forEach(k => delete initialQuaternions[k]);
          Object.keys(initialPositions).forEach(k => delete initialPositions[k]);

          modelRoot = gltf.scene;

          // Auto-center and ground model
          const box = new THREE.Box3().setFromObject(modelRoot);
          const center = box.getCenter(new THREE.Vector3());
          modelRoot.position.x = -center.x;
          modelRoot.position.y = -box.min.y;
          modelRoot.position.z = -center.z;
          restModelRootPos.copy(modelRoot.position);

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
              initialQuaternions[child.name] = child.quaternion.clone();
              initialPositions[child.name] = child.position.clone();
            }
          });

          scene.add(modelRoot);

          // Check for custom rig profile file or use dynamic auto-calibration
          tryLoadRigProfile(path, (customProfile) => {
            if (loadToken !== activeLoadToken) return;
            if (customProfile) {
              applyRigProfile(customProfile);
              console.log(`[predd3d] 📄 Applied custom Rig Profile for: ${path}`);
            } else {
              calibrateModel();
              console.log(`[predd3d] ⚡ Used dynamic auto-calibration for: ${path}`);
            }
            // A rig profile passed programmatically via applyRigProfile()
            // overrides both the companion *_rig.json and auto-calibration,
            // even if it was applied before this model finished loading.
            if (programmaticRigProfile) {
              applyRigProfile(programmaticRigProfile);
              console.log(`[predd3d] 📄 Re-applied programmatic Rig Profile for: ${path}`);
            }
            cacheRestWorldTransforms();
            calibrateFingers();
            validateModelRig();
            console.log(`[predd3d] Successfully loaded 3D Model: ${path} (${Object.keys(bones).length} bones)`);

            if (currentPose) applyPose(currentPose);
            else applyNeutralStance();
          });
        },
        undefined,
        () => {
          if (loadToken !== activeLoadToken) return;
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
      const lowerB = bName.toLowerCase();
      if (
        lowerB === lowerName ||
        lowerB.endsWith(':' + lowerName) ||
        lowerB === 'mixamorig' + lowerName
      ) {
        return bones[bName];
      }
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
    if (sampleNames.some(n => n.startsWith('mixamorig')))                       detectedType = 'Mixamo';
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

  function applyCharSpaceRotation(bone, charQuat) {
    if (!bone || !initialQuaternions[bone.name] || !restParentWorldQuats[bone.name]) return;
    const pWQ = restParentWorldQuats[bone.name];
    const qLocal = pWQ.clone().invert().multiply(charQuat).multiply(pWQ).multiply(initialQuaternions[bone.name]);
    bone.quaternion.copy(qLocal);
  }

  function calibrateFingers() {
    if (!modelRoot) return;
    resetBones();
    modelRoot.updateMatrixWorld(true);

    const DELTA = 0.25;
    for (const side of ['Left', 'Right']) {
      const arm = getBone(`${side}Arm`);
      const elbow = getBone(`${side}ForeArm`);
      const idx1 = getBone(`${side}HandIndex1`) || getBone(`${side}HandIndex`);
      const idx3 = getBone(`${side}HandIndex3`) || getBone(`${side}HandIndex2`);
      if (!idx1 || !idx3 || !initialRotations[idx1.name]) continue;

      let isTPose = false;
      if (arm && elbow) {
        const aP = new THREE.Vector3(); arm.getWorldPosition(aP);
        const eP = new THREE.Vector3(); elbow.getWorldPosition(eP);
        const d = eP.sub(aP);
        const deg = rad2deg(Math.atan2(Math.abs(d.x), Math.max(-d.y, 0.001)));
        isTPose = deg > 60;
      }

      let bestAx = 'z';
      let bestSign = 1;
      let bestScore = -Infinity;
      for (const ax of ['x', 'y', 'z']) {
        const p0 = new THREE.Vector3(); idx3.getWorldPosition(p0);
        idx1.rotation[ax] += DELTA;
        modelRoot.updateMatrixWorld(true);
        const p1 = new THREE.Vector3(); idx3.getWorldPosition(p1);
        idx1.rotation.copy(initialRotations[idx1.name]);
        modelRoot.updateMatrixWorld(true);

        const diff = p1.sub(p0);
        // In T-pose palms face down (-Y). In A-pose palms face inward toward body center (Left: -X, Right: +X).
        const score = isTPose ? -diff.y : (side === 'Left' ? -diff.x : diff.x);
        if (Math.abs(score) > bestScore) {
          bestScore = Math.abs(score);
          bestAx = ax;
          bestSign = score >= 0 ? 1 : -1;
        }
      }
      if (side === 'Left') cal.lFingers = { axis: bestAx, sign: bestSign };
      else cal.rFingers = { axis: bestAx, sign: bestSign };

      // Calibrate Thumb separately: curl toward Pinky1 across the palm
      const t1 = getBone(`${side}HandThumb1`);
      const t3 = getBone(`${side}HandThumb3`) || getBone(`${side}HandThumb2`);
      const p1 = getBone(`${side}HandPinky1`);
      if (t1 && t3 && p1 && initialRotations[t1.name]) {
        const pPinky = new THREE.Vector3(); p1.getWorldPosition(pPinky);
        const pThumb = new THREE.Vector3(); t3.getWorldPosition(pThumb);
        const toPinky = pPinky.sub(pThumb).normalize();

        let tAx = 'z';
        let tSign = 1;
        let tBest = -Infinity;
        for (const ax of ['x', 'y', 'z']) {
          const tp0 = new THREE.Vector3(); t3.getWorldPosition(tp0);
          t1.rotation[ax] += DELTA;
          modelRoot.updateMatrixWorld(true);
          const tp1 = new THREE.Vector3(); t3.getWorldPosition(tp1);
          t1.rotation.copy(initialRotations[t1.name]);
          modelRoot.updateMatrixWorld(true);

          const score = tp1.sub(tp0).dot(toPinky);
          if (Math.abs(score) > tBest) {
            tBest = Math.abs(score);
            tAx = ax;
            tSign = score >= 0 ? 1 : -1;
          }
        }
        if (side === 'Left') cal.lThumb = { axis: tAx, sign: tSign };
        else cal.rThumb = { axis: tAx, sign: tSign };
      }
    }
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
    cacheRestWorldTransforms();

    const DELTA = 0.15; // probe test rotation in radians (~8.6 deg)

    function probeAxis(bone, downstream, axis) {
      if (!bone || !downstream) return new THREE.Vector3();
      const before = new THREE.Vector3();
      downstream.getWorldPosition(before);
      const old = bone.rotation[axis];
      bone.rotation[axis] += DELTA;
      modelRoot.updateMatrixWorld(true);
      const after = new THREE.Vector3();
      downstream.getWorldPosition(after);
      bone.rotation[axis] = old;
      modelRoot.updateMatrixWorld(true);
      return after.sub(before);
    }

    function probeBestAxis(bone, downstream, targetVec) {
      let bestAx = 'x', bestSign = 1, bestDot = -Infinity;
      for (const ax of ['x', 'y', 'z']) {
        const d = probeAxis(bone, downstream, ax);
        const dot = d.dot(targetVec);
        if (Math.abs(dot) > bestDot) {
          bestDot = Math.abs(dot);
          bestAx = ax;
          bestSign = dot >= 0 ? 1 : -1;
        }
      }
      return { axis: bestAx, sign: bestSign };
    }

    // 1. Left Arm (Abduction & Flexion & Rest Hang)
    const lArm      = getBone('LeftArm');
    const lForeArm  = getBone('LeftForeArm');
    const lHand     = getBone('LeftHand') || lForeArm;
    if (lArm && lHand) {
      const pX = probeAxis(lArm, lHand, 'x');
      const pY = probeAxis(lArm, lHand, 'y');
      const pZ = probeAxis(lArm, lHand, 'z');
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

      const armPos = new THREE.Vector3(); lArm.getWorldPosition(armPos);
      const upperEnd = new THREE.Vector3(); (lForeArm || lHand).getWorldPosition(upperEnd);
      const dir = upperEnd.sub(armPos);
      const restAngle = Math.atan2(Math.abs(dir.x), Math.max(-dir.y, 0.001));
      const hangDrop = Math.max(0, restAngle - deg2rad(10));

      cal.lArm = { flexAxis, flexSign, abdAxis, abdSign, hangDrop };
    }

    // 2. Right Arm (Abduction & Flexion & Rest Hang)
    const rArm      = getBone('RightArm');
    const rForeArm  = getBone('RightForeArm');
    const rHand     = getBone('RightHand') || rForeArm;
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
      const upperEnd = new THREE.Vector3(); (rForeArm || rHand).getWorldPosition(upperEnd);
      const dir = upperEnd.sub(armPos);
      const restAngle = Math.atan2(Math.abs(dir.x), Math.max(-dir.y, 0.001));
      const hangDrop = Math.max(0, restAngle - deg2rad(10));

      cal.rArm = { flexAxis, flexSign, abdAxis, abdSign, hangDrop };
    }

    // 3. Elbows: put arms in neutral hang FIRST, then probe ForeArm axis that moves Hand forward (+Z)
    if (lArm && lForeArm && lHand) {
      applyCharSpaceRotation(lArm, new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), -cal.lArm.hangDrop));
      modelRoot.updateMatrixWorld(true);
      cal.lElbow = probeBestAxis(lForeArm, lHand, new THREE.Vector3(0, 0, 1));
      resetBones();
    }
    if (rArm && rForeArm && rHand) {
      applyCharSpaceRotation(rArm, new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), cal.rArm.hangDrop));
      modelRoot.updateMatrixWorld(true);
      cal.rElbow = probeBestAxis(rForeArm, rHand, new THREE.Vector3(0, 0, 1));
      resetBones();
    }

    // 4. Hips & Thighs
    const lUpLeg = getBone('LeftUpLeg');
    const lLeg   = getBone('LeftLeg');
    if (lUpLeg && lLeg) {
      const f = probeBestAxis(lUpLeg, lLeg, new THREE.Vector3(0, 0, 1));
      const a = probeBestAxis(lUpLeg, lLeg, new THREE.Vector3(1, 0, 0));
      cal.lHip = { flexAxis: f.axis, flexSign: f.sign, abdAxis: a.axis, abdSign: a.sign };
    }

    const rUpLeg = getBone('RightUpLeg');
    const rLeg   = getBone('RightLeg');
    if (rUpLeg && rLeg) {
      const f = probeBestAxis(rUpLeg, rLeg, new THREE.Vector3(0, 0, 1));
      const a = probeBestAxis(rUpLeg, rLeg, new THREE.Vector3(-1, 0, 0));
      cal.rHip = { flexAxis: f.axis, flexSign: f.sign, abdAxis: a.axis, abdSign: a.sign };
    }

    // 5. Knees (bend moves foot backward -Z)
    if (lLeg && lFoot) cal.lKnee = probeBestAxis(lLeg, lFoot, new THREE.Vector3(0, 0, -1));
    const rFoot = getBone('RightFoot');
    if (rLeg && rFoot) cal.rKnee = probeBestAxis(rLeg, rFoot, new THREE.Vector3(0, 0, -1));

    // 6. Ankles (dorsiflexion moves toes upward +Y)
    if (lFoot && lToe) cal.lAnkle = probeBestAxis(lFoot, lToe, new THREE.Vector3(0, 1, 0));
    const rToe = getBone('RightToeBase');
    if (rFoot && rToe) cal.rAnkle = probeBestAxis(rFoot, rToe, new THREE.Vector3(0, 1, 0));

    console.log('[predd3d] Universal Kinematic Auto-Calibration Complete:', JSON.stringify(cal));
  }

  function tryLoadRigProfile(modelPath, callback) {
    const jsonPath = modelPath.replace(/\.glb$/i, '_rig.json');
    const candidates = [
      jsonPath,
      ...resolveAssetCandidates(jsonPath),
      jsonPath.replace(/^assets\//, ''),
    ];
    const uniqueCandidates = [...new Set(candidates)];

    function tryFetch(i) {
      if (i >= uniqueCandidates.length) {
        callback(null);
        return;
      }
      fetch(uniqueCandidates[i])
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
      if (k.leftHip) cal.lHip = { flexAxis: k.leftHip.flexionAxis || 'x', flexSign: k.leftHip.flexionSign !== undefined ? k.leftHip.flexionSign : -1, abdAxis: k.leftHip.abductionAxis || 'z', abdSign: k.leftHip.abductionSign !== undefined ? k.leftHip.abductionSign : 1 };
      if (k.rightHip) cal.rHip = { flexAxis: k.rightHip.flexionAxis || 'x', flexSign: k.rightHip.flexionSign !== undefined ? k.rightHip.flexionSign : -1, abdAxis: k.rightHip.abductionAxis || 'z', abdSign: k.rightHip.abductionSign !== undefined ? k.rightHip.abductionSign : -1 };
      if (k.leftKnee) cal.lKnee = { axis: k.leftKnee.axis || 'x', sign: k.leftKnee.sign !== undefined ? k.leftKnee.sign : -1 };
      if (k.rightKnee) cal.rKnee = { axis: k.rightKnee.axis || 'x', sign: k.rightKnee.sign !== undefined ? k.rightKnee.sign : -1 };
      if (k.leftAnkle) cal.lAnkle = { axis: k.leftAnkle.axis || 'x', sign: k.leftAnkle.sign !== undefined ? k.leftAnkle.sign : 1 };
      if (k.rightAnkle) cal.rAnkle = { axis: k.rightAnkle.axis || 'x', sign: k.rightAnkle.sign !== undefined ? k.rightAnkle.sign : 1 };
    }
  }

  function resetBones() {
    for (const name in bones) {
      if (initialQuaternions[name]) bones[name].quaternion.copy(initialQuaternions[name]);
      if (initialPositions[name]) bones[name].position.copy(initialPositions[name]);
    }
  }

  /**
   * applyNeutralStance()
   * Relaxes the model into a natural anatomical hang, whether rest pose was T-pose or A-pose.
   */
  function applyNeutralStance() {
    if (!modelRoot) return;
    resetBones();
    modelRoot.position.copy(restModelRootPos);

    const lArm = getBone('LeftArm');
    if (lArm && cal.lArm) {
      applyCharSpaceRotation(
        lArm,
        new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), -cal.lArm.hangDrop)
      );
    }
    const rArm = getBone('RightArm');
    if (rArm && cal.rArm) {
      applyCharSpaceRotation(
        rArm,
        new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), cal.rArm.hangDrop)
      );
    }
    modelRoot.updateMatrixWorld(true);
  }

  /**
   * applyPose()
   * Maps Flutter HumanPose anatomical angles to 3D skeleton using character-space
   * quaternion kinematics and exact world-space foot grounding.
   */
  function applyPose(pose) {
    if (!pose) return;
    currentPose = pose;
    if (!modelRoot || Object.keys(bones).length === 0) return;

    resetBones();
    modelRoot.position.copy(restModelRootPos);

    const lLegData = pose.leftLeg || {};
    const rLegData = pose.rightLeg || {};

    // ── 1. SPINE & NECK (Character-space rotations) ──
    const spineData = pose.spine || {};
    const spine = getBone('Spine');
    if (spine) {
      const qSpine = new THREE.Quaternion()
        .setFromAxisAngle(new THREE.Vector3(0, 1, 0), deg2rad(spineData.lowerRotation || 0))
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(1, 0, 0), deg2rad(spineData.lowerFlexion || 0)))
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, -1), deg2rad(spineData.lowerLateralBend || 0)));
      applyCharSpaceRotation(spine, qSpine);
    }
    const spine1 = getBone('Spine1') || getBone('Spine2');
    if (spine1) {
      const qSpine1 = new THREE.Quaternion()
        .setFromAxisAngle(new THREE.Vector3(0, 1, 0), deg2rad(spineData.midRotation || 0) * 0.6)
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(1, 0, 0), deg2rad(spineData.midFlexion || 0) * 0.6))
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, -1), deg2rad(spineData.midLateralBend || 0) * 0.6));
      applyCharSpaceRotation(spine1, qSpine1);
    }
    const neck = getBone('Neck') || getBone('Head');
    if (neck) {
      const qNeck = new THREE.Quaternion()
        .setFromAxisAngle(new THREE.Vector3(0, 1, 0), deg2rad(spineData.neckRotation || 0))
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(1, 0, 0), deg2rad(spineData.neckFlexion || 0)))
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, -1), deg2rad(spineData.neckLateralBend || 0)));
      applyCharSpaceRotation(neck, qNeck);
    }

    // ── 2. LEFT ARM (Character-space ball-and-socket shoulder + calibrated elbow hinge) ──
    const lArmData = pose.leftArm || {};
    const lArm = getBone('LeftArm');
    if (lArm && cal.lArm) {
      const abdRad  = deg2rad(lArmData.shoulderAbduction || 0);
      const flexRad = deg2rad(lArmData.shoulderFlexion || 0);
      const rotRad  = deg2rad(lArmData.shoulderRotation || 0);

      const qArm = new THREE.Quaternion()
        .setFromAxisAngle(new THREE.Vector3(-1, 0, 0), flexRad)
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), abdRad - cal.lArm.hangDrop))
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 1, 0), rotRad));
      applyCharSpaceRotation(lArm, qArm);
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
      lHand.rotation.x = init.x - deg2rad(hd.wristFlexion || 0);
      lHand.rotation.z = init.z + deg2rad(hd.wristDeviation || 0);
      applyFingers('Left', hd);
    }

    // ── 3. RIGHT ARM ──
    const rArmData = pose.rightArm || {};
    const rArm = getBone('RightArm');
    if (rArm && cal.rArm) {
      const abdRad  = deg2rad(rArmData.shoulderAbduction || 0);
      const flexRad = deg2rad(rArmData.shoulderFlexion || 0);
      const rotRad  = deg2rad(rArmData.shoulderRotation || 0);

      const qArm = new THREE.Quaternion()
        .setFromAxisAngle(new THREE.Vector3(-1, 0, 0), flexRad)
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, -1), abdRad - cal.rArm.hangDrop))
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, -1, 0), rotRad));
      applyCharSpaceRotation(rArm, qArm);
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
      rHand.rotation.x = init.x + deg2rad(hd.wristFlexion || 0);
      rHand.rotation.z = init.z - deg2rad(hd.wristDeviation || 0);
      applyFingers('Right', hd);
    }

    // ── 4. LEFT LEG ──
    const lUpLeg = getBone('LeftUpLeg');
    if (lUpLeg) {
      const hipFlexRad = deg2rad(lLegData.hipFlexion || 0);
      const hipAbdRad  = deg2rad(lLegData.hipAbduction || 0);
      const hipRotRad  = deg2rad(lLegData.hipRotation || 0);
      const qHip = new THREE.Quaternion()
        .setFromAxisAngle(new THREE.Vector3(-1, 0, 0), hipFlexRad)
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), hipAbdRad))
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 1, 0), hipRotRad));
      applyCharSpaceRotation(lUpLeg, qHip);
    }

    const lLeg = getBone('LeftLeg');
    if (lLeg && initialRotations[lLeg.name] && cal.lKnee) {
      lLeg.rotation.copy(initialRotations[lLeg.name]);
      lLeg.rotation[cal.lKnee.axis] += cal.lKnee.sign * deg2rad(lLegData.kneeFlexion || 0);
    }

    const lFootB = getBone('LeftFoot');
    if (lFootB && initialRotations[lFootB.name] && cal.lAnkle) {
      lFootB.rotation.copy(initialRotations[lFootB.name]);
      lFootB.rotation[cal.lAnkle.axis] += cal.lAnkle.sign * deg2rad(lLegData.ankleFlexion || 0);
      lFootB.rotation.z += deg2rad(lLegData.footRotation || 0);
    }

    // ── 5. RIGHT LEG ──
    const rUpLeg = getBone('RightUpLeg');
    if (rUpLeg) {
      const hipFlexRad = deg2rad(rLegData.hipFlexion || 0);
      const hipAbdRad  = deg2rad(rLegData.hipAbduction || 0);
      const hipRotRad  = deg2rad(rLegData.hipRotation || 0);
      const qHip = new THREE.Quaternion()
        .setFromAxisAngle(new THREE.Vector3(-1, 0, 0), hipFlexRad)
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, -1), hipAbdRad))
        .multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, -1, 0), hipRotRad));
      applyCharSpaceRotation(rUpLeg, qHip);
    }

    const rLeg = getBone('RightLeg');
    if (rLeg && initialRotations[rLeg.name] && cal.rKnee) {
      rLeg.rotation.copy(initialRotations[rLeg.name]);
      rLeg.rotation[cal.rKnee.axis] += cal.rKnee.sign * deg2rad(rLegData.kneeFlexion || 0);
    }

    const rFootB = getBone('RightFoot');
    if (rFootB && initialRotations[rFootB.name] && cal.rAnkle) {
      rFootB.rotation.copy(initialRotations[rFootB.name]);
      rFootB.rotation[cal.rAnkle.axis] += cal.rAnkle.sign * deg2rad(rLegData.ankleFlexion || 0);
      rFootB.rotation.z -= deg2rad(rLegData.footRotation || 0);
    }

    // ── 6. EXACT WORLD-SPACE FLOOR GROUNDING (PREVENTS SQUAT SINKING OR FLOATING) ──
    modelRoot.updateMatrixWorld(true);
    let minDeltaY = Infinity;
    const tmpPos = new THREE.Vector3();
    for (const key of ['LeftFoot', 'RightFoot', 'LeftToeBase', 'RightToeBase']) {
      const b = getBone(key);
      if (b && restFootYs[key] !== undefined) {
        b.getWorldPosition(tmpPos);
        const delta = tmpPos.y - restFootYs[key];
        if (delta < minDeltaY) minDeltaY = delta;
      }
    }
    if (minDeltaY !== Infinity) {
      modelRoot.position.y = restModelRootPos.y - minDeltaY;
    }

    // Subtle squat balance shift backward so center of mass stays over ankles
    const minKnee = Math.min(lLegData.kneeFlexion || 0, rLegData.kneeFlexion || 0);
    if (minKnee > 10) {
      modelRoot.position.z = restModelRootPos.z - Math.sin(deg2rad(Math.min(minKnee, 110)) * 0.5) * 0.14;
    }
    modelRoot.updateMatrixWorld(true);
  }

  function applyFingers(side, handData) {
    const fingerCal = side === 'Left' ? cal.lFingers : cal.rFingers;
    const thumbCal = side === 'Left' ? cal.lThumb : cal.rThumb;

    const fingerNames = ['Thumb', 'Index', 'Middle', 'Ring', 'Pinky'];
    for (const fName of fingerNames) {
      const fData = handData[fName.toLowerCase()];
      if (!fData) continue;
      const isThumb = fName === 'Thumb';
      const activeCal = isThumb ? thumbCal : fingerCal;
      const ax = (activeCal && activeCal.axis) ? activeCal.axis : 'z';
      const sign = (activeCal && activeCal.sign !== undefined) ? activeCal.sign : (side === 'Left' ? -1 : 1);

      const mcp = fData.mcpFlexion || 0;
      const pip = fData.pipFlexion || 0;
      const dip = fData.dipFlexion || 0;
      const b1 = getBone(`${side}Hand${fName}1`) || getBone(`${side}Hand${fName}`);
      if (b1 && initialRotations[b1.name]) b1.rotation[ax] = initialRotations[b1.name][ax] + sign * deg2rad(mcp);
      const b2 = getBone(`${side}Hand${fName}2`);
      if (b2 && initialRotations[b2.name]) b2.rotation[ax] = initialRotations[b2.name][ax] + sign * deg2rad(pip);
      const b3 = getBone(`${side}Hand${fName}3`);
      if (b3 && initialRotations[b3.name]) b3.rotation[ax] = initialRotations[b3.name][ax] + sign * deg2rad(dip);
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
    programmaticRigProfile = p;
    applyRigProfile(p);
    cacheRestWorldTransforms();
    calibrateFingers();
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
      camera.position.set(DEFAULT_CAM_POS.x, DEFAULT_CAM_POS.y, DEFAULT_CAM_POS.z);
      controls.target.set(DEFAULT_CAM_TARGET.x, DEFAULT_CAM_TARGET.y, DEFAULT_CAM_TARGET.z);
      controls.update();
    }
  };
})();
