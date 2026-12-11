//
//  AlokSceneView.swift — visualizador 3D del personaje
//
//  Alok se construye con geometría de SceneKit (no hay malla original del juego en el
//  contenedor: los bundles son Unity y no se pueden abrir en SceneKit). Lo que sí es
//  real es el comportamiento: cada prenda elegida cambia el material/geometría del
//  cuerpo en el mismo frame, sin reiniciar la vista, y la cámara se puede orbitar.
//
//  Piezas: cabeza, pelo, gorro, máscara, maquillaje, torso (camisa), caderas y piernas
//  (pantalón), mangas, brazos, manos y zapatos. El conjunto («traje») pinta las tres
//  piezas base y las categorías sueltas mandan encima.
//
import SwiftUI
import SceneKit
import UIKit

struct AlokSceneView: UIViewRepresentable {

    /// Ranura (`part`) -> prenda. Vacío = personaje con la ropa por defecto.
    var selection: [String: WardrobeItem]
    var autoRotate: Bool = true

    func makeCoordinator() -> Coordinator { Coordinator(rig: AlokRig()) }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = context.coordinator.rig.scene
        view.pointOfView = context.coordinator.rig.cameraNode
        view.allowsCameraControl = true
        view.autoenablesDefaultLighting = false
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.backgroundColor = .clear
        view.isOpaque = false
        context.coordinator.rig.setAutoRotate(autoRotate)
        context.coordinator.rig.apply(selection)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.rig.apply(selection)
        context.coordinator.rig.setAutoRotate(autoRotate)
    }

    final class Coordinator {
        let rig: AlokRig
        init(rig: AlokRig) { self.rig = rig }
    }
}

// MARK: - Paleta determinista por ID

enum WardrobePalette {

    /// Mismo ID -> mismo color, siempre. Los ids conocidos del dump tienen su tono real.
    static func color(_ identity: String) -> UIColor {
        let id = identity.lowercased()
        if id.contains("idol54")     { return UIColor(red: 0.36, green: 0.16, blue: 0.53, alpha: 1) }
        if id.contains("blackdress") || id.contains("black") {
            return UIColor(red: 0.09, green: 0.09, blue: 0.11, alpha: 1)
        }
        if id.contains("white")      { return UIColor(red: 0.93, green: 0.93, blue: 0.95, alpha: 1) }
        if id.contains("gold")       { return UIColor(red: 0.79, green: 0.64, blue: 0.18, alpha: 1) }
        if id.contains("red")        { return UIColor(red: 0.70, green: 0.09, blue: 0.18, alpha: 1) }
        if id.contains("blue")       { return UIColor(red: 0.13, green: 0.31, blue: 0.85, alpha: 1) }
        if id.contains("green")      { return UIColor(red: 0.09, green: 0.64, blue: 0.29, alpha: 1) }
        let h = hash(identity)
        let hue = CGFloat(h % 360) / 360.0
        return UIColor(hue: hue, saturation: 0.52, brightness: 0.82, alpha: 1)
    }

    static func accent(_ identity: String) -> UIColor {
        let base = color(identity)
        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        base.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return UIColor(hue: (h + 0.46).truncatingRemainder(dividingBy: 1),
                       saturation: min(1, s + 0.2),
                       brightness: min(1, b + 0.18),
                       alpha: 1)
    }

    static func swiftUIColor(_ identity: String) -> Color { Color(uiColor: color(identity)) }

    static func swiftAccent(_ identity: String) -> Color { Color(uiColor: accent(identity)) }

    private static func hash(_ s: String) -> Int {
        var h = 2_166_136_261
        for u in s.unicodeScalars {
            h = (h ^ Int(u.value)) &* 16_777_619
            h = h & 0x7fff_ffff
        }
        return h
    }
}

// MARK: - Rig

final class AlokRig {

    let scene = SCNScene()
    let character = SCNNode()
    let cameraNode = SCNNode()

    private var mats: [String: SCNMaterial] = [:]
    private var nodes: [String: SCNNode] = [:]

    private let skin = UIColor(red: 0.71, green: 0.50, blue: 0.35, alpha: 1)

    init() {
        buildFloor()
        buildCharacter()
        buildCamera()
        buildLights()
        apply([:])
    }

    // MARK: Materiales

    private func material(_ key: String, color: UIColor, metal: Double = 0.05,
                          rough: Double = 0.62, emission: UIColor? = nil) -> SCNMaterial {
        if let existing = mats[key] {
            existing.diffuse.contents = color
            return existing
        }
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.metalness.contents = metal
        m.roughness.contents = rough
        if let emission { m.emission.contents = emission }
        m.isDoubleSided = false
        mats[key] = m
        return m
    }

    private func add(_ name: String, _ geometry: SCNGeometry, _ material: SCNMaterial,
                     _ position: SCNVector3, _ rotation: SCNVector3 = SCNVector3(0, 0, 0)) -> SCNNode {
        let n = SCNNode(geometry: geometry)
        n.name = name
        n.position = position
        n.eulerAngles = rotation
        n.geometry?.firstMaterial = material
        nodes[name] = n
        character.addChildNode(n)
        return n
    }

    // MARK: Construcción

    private func buildCharacter() {
        scene.rootNode.addChildNode(character)

        // --- piernas ---
        let legGeo = SCNCapsule(capRadius: 0.078, height: 0.80)
        legGeo.radialSegmentCount = 28
        _ = add("pantsL", legGeo,
                material("pants", color: UIColor(red: 0.16, green: 0.18, blue: 0.24, alpha: 1)),
                SCNVector3(-0.098, 0.53, 0))
        _ = add("pantsR", legGeo, mats["pants"]!, SCNVector3(0.098, 0.53, 0))

        // --- caderas ---
        let hipGeo = SCNBox(width: 0.34, height: 0.20, length: 0.21, chamferRadius: 0.06)
        _ = add("pantsHip", hipGeo, mats["pants"]!, SCNVector3(0, 0.98, 0))

        // --- torso ---
        let torsoGeo = SCNBox(width: 0.40, height: 0.46, length: 0.22, chamferRadius: 0.09)
        _ = add("shirtTorso", torsoGeo,
                material("shirt", color: UIColor(red: 0.20, green: 0.20, blue: 0.23, alpha: 1)),
                SCNVector3(0, 1.26, 0))

        let shoulderGeo = SCNSphere(radius: 0.085)
        shoulderGeo.segmentCount = 32
        _ = add("shoulderL", shoulderGeo, mats["shirt"]!, SCNVector3(-0.205, 1.40, 0))
        _ = add("shoulderR", shoulderGeo, mats["shirt"]!, SCNVector3(0.205, 1.40, 0))

        // --- mangas y brazos ---
        let sleeveGeo = SCNCylinder(radius: 0.068, height: 0.16)
        sleeveGeo.radialSegmentCount = 24
        _ = add("sleeveL", sleeveGeo, mats["shirt"]!,
                SCNVector3(-0.225, 1.31, 0), SCNVector3(0, 0, 0.16))
        _ = add("sleeveR", sleeveGeo, mats["shirt"]!,
                SCNVector3(0.225, 1.31, 0), SCNVector3(0, 0, -0.16))

        let armGeo = SCNCapsule(capRadius: 0.052, height: 0.42)
        armGeo.radialSegmentCount = 24
        _ = add("armL", armGeo,
                material("skin", color: skin, metal: 0.02, rough: 0.55),
                SCNVector3(-0.235, 1.05, 0), SCNVector3(0, 0, 0.13))
        _ = add("armR", armGeo, mats["skin"]!,
                SCNVector3(0.235, 1.05, 0), SCNVector3(0, 0, -0.13))

        let handGeo = SCNSphere(radius: 0.055)
        handGeo.segmentCount = 28
        _ = add("handL", handGeo, mats["skin"]!, SCNVector3(-0.262, 0.82, 0))
        _ = add("handR", handGeo, mats["skin"]!, SCNVector3(0.262, 0.82, 0))

        // --- cuello ---
        let neckGeo = SCNCylinder(radius: 0.048, height: 0.09)
        neckGeo.radialSegmentCount = 24
        _ = add("neck", neckGeo, mats["skin"]!, SCNVector3(0, 1.50, 0))

        // --- cabeza ---
        let headGeo = SCNSphere(radius: 0.118)
        headGeo.segmentCount = 48
        let head = add("head", headGeo, mats["skin"]!, SCNVector3(0, 1.63, 0))
        head.scale = SCNVector3(0.94, 1.06, 0.98)

        let jawGeo = SCNSphere(radius: 0.082)
        jawGeo.segmentCount = 32
        let jaw = add("jaw", jawGeo, mats["skin"]!, SCNVector3(0, 1.555, 0.026))
        jaw.scale = SCNVector3(1.0, 0.72, 0.9)

        // ojos
        let eyeGeo = SCNSphere(radius: 0.017)
        eyeGeo.segmentCount = 20
        let eyeMat = material("eye", color: UIColor(red: 0.08, green: 0.07, blue: 0.09, alpha: 1),
                              metal: 0.0, rough: 0.25)
        _ = add("eyeL", eyeGeo, eyeMat, SCNVector3(-0.042, 1.652, 0.104))
        _ = add("eyeR", eyeGeo, eyeMat, SCNVector3(0.042, 1.652, 0.104))

        // cejas
        let browGeo = SCNBox(width: 0.048, height: 0.012, length: 0.014, chamferRadius: 0.005)
        let browMat = material("brow", color: UIColor(red: 0.12, green: 0.09, blue: 0.08, alpha: 1),
                               metal: 0.0, rough: 0.8)
        _ = add("browL", browGeo, browMat, SCNVector3(-0.042, 1.681, 0.102))
        _ = add("browR", browGeo, browMat, SCNVector3(0.042, 1.681, 0.102))

        // nariz y boca
        let noseGeo = SCNBox(width: 0.026, height: 0.032, length: 0.03, chamferRadius: 0.01)
        _ = add("nose", noseGeo, mats["skin"]!, SCNVector3(0, 1.625, 0.113))
        let mouthGeo = SCNBox(width: 0.055, height: 0.012, length: 0.014, chamferRadius: 0.005)
        _ = add("mouth", mouthGeo,
                material("mouth", color: UIColor(red: 0.38, green: 0.19, blue: 0.19, alpha: 1), rough: 0.5),
                SCNVector3(0, 1.582, 0.104))

        // --- pelo base ---
        let hairGeo = SCNSphere(radius: 0.126)
        hairGeo.segmentCount = 40
        let hair = add("hair", hairGeo,
                       material("hair", color: UIColor(red: 0.13, green: 0.10, blue: 0.09, alpha: 1),
                                metal: 0.05, rough: 0.75),
                       SCNVector3(0, 1.678, -0.012))
        hair.scale = SCNVector3(1.0, 0.82, 1.0)

        let fringeGeo = SCNBox(width: 0.20, height: 0.045, length: 0.09, chamferRadius: 0.02)
        _ = add("hairFront", fringeGeo, mats["hair"]!,
                SCNVector3(0, 1.712, 0.062), SCNVector3(0.18, 0, 0))

        let backGeo = SCNBox(width: 0.19, height: 0.20, length: 0.08, chamferRadius: 0.03)
        _ = add("hairBack", backGeo, mats["hair"]!, SCNVector3(0, 1.628, -0.088))

        // --- gorro (oculto hasta elegir uno en Cabeza) ---
        let hatGeo = SCNCylinder(radius: 0.128, height: 0.085)
        hatGeo.radialSegmentCount = 40
        let hat = add("hat", hatGeo,
                      material("hat", color: UIColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1)),
                      SCNVector3(0, 1.782, -0.004))
        hat.isHidden = true

        let brimGeo = SCNTorus(ringRadius: 0.165, pipeRadius: 0.017)
        brimGeo.ringSegmentCount = 48
        let brim = add("hatBrim", brimGeo, mats["hat"]!, SCNVector3(0, 1.748, -0.004))
        brim.isHidden = true

        // --- máscara ---
        let maskGeo = SCNBox(width: 0.175, height: 0.085, length: 0.045, chamferRadius: 0.018)
        let mask = add("mask", maskGeo,
                       material("mask", color: UIColor(red: 0.14, green: 0.14, blue: 0.16, alpha: 1),
                                metal: 0.15, rough: 0.45),
                       SCNVector3(0, 1.596, 0.084))
        mask.isHidden = true

        // --- maquillaje ---
        let makeGeo = SCNBox(width: 0.155, height: 0.045, length: 0.012, chamferRadius: 0.014)
        let make = add("makeup", makeGeo,
                       material("makeup", color: UIColor(red: 0.45, green: 0.12, blue: 0.28, alpha: 1),
                                metal: 0.2, rough: 0.4),
                       SCNVector3(0, 1.653, 0.111))
        make.isHidden = true

        // --- zapatos ---
        let shoeGeo = SCNBox(width: 0.105, height: 0.085, length: 0.245, chamferRadius: 0.032)
        _ = add("shoeL", shoeGeo,
                material("shoe", color: UIColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1),
                         metal: 0.10, rough: 0.5),
                SCNVector3(-0.098, 0.048, 0.038))
        _ = add("shoeR", shoeGeo, mats["shoe"]!, SCNVector3(0.098, 0.048, 0.038))

        let spin = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 24)
        character.runAction(.repeatForever(spin), forKey: "spin")
    }

    private func buildFloor() {
        let geo = SCNCylinder(radius: 0.80, height: 0.02)
        geo.radialSegmentCount = 64
        let mat = SCNMaterial()
        mat.lightingModel = .physicallyBased
        mat.diffuse.contents = UIColor(red: 0.07, green: 0.07, blue: 0.09, alpha: 1)
        mat.metalness.contents = 0.35
        mat.roughness.contents = 0.42
        let floor = SCNNode(geometry: geo)
        floor.position = SCNVector3(0, -0.012, 0)
        scene.rootNode.addChildNode(floor)

        let ringGeo = SCNTorus(ringRadius: 0.52, pipeRadius: 0.0035)
        ringGeo.ringSegmentCount = 96
        let ringMat = SCNMaterial()
        ringMat.lightingModel = .constant
        ringMat.diffuse.contents = UIColor(red: 0.85, green: 0.12, blue: 0.18, alpha: 0.85)
        ringMat.emission.contents = UIColor(red: 0.85, green: 0.12, blue: 0.18, alpha: 1)
        let ring = SCNNode(geometry: ringGeo)
        ring.position = SCNVector3(0, 0.002, 0)
        ring.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
        scene.rootNode.addChildNode(ring)
    }

    private func buildCamera() {
        let cam = SCNCamera()
        cam.fieldOfView = 34
        cam.zNear = 0.1
        cam.zFar = 40
        cam.wantsHDR = true
        cam.wantsExposureAdaptation = false
        cam.bloomIntensity = 0.35
        cam.bloomThreshold = 0.75
        cam.bloomBlurRadius = 12
        cameraNode.camera = cam
        cameraNode.position = SCNVector3(0, 1.02, 3.10)

        let target = SCNNode()
        target.position = SCNVector3(0, 0.92, 0)
        scene.rootNode.addChildNode(target)
        cameraNode.constraints = [SCNLookAtConstraint(target: target)]
        scene.rootNode.addChildNode(cameraNode)
    }

    private func buildLights() {
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.color = UIColor(red: 0.55, green: 0.58, blue: 0.68, alpha: 1)
        ambient.intensity = 260
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        let key = SCNLight()
        key.type = .directional
        key.color = UIColor(red: 1.0, green: 0.97, blue: 0.92, alpha: 1)
        key.intensity = 980
        key.castsShadow = true
        key.shadowMode = .deferred
        key.shadowSampleCount = 16
        key.shadowRadius = 7
        key.shadowColor = UIColor(white: 0, alpha: 0.55)
        key.orthographicScale = 3
        key.shadowMapSize = CGSize(width: 2048, height: 2048)
        let keyNode = SCNNode()
        keyNode.light = key
        keyNode.position = SCNVector3(-1.6, 3.2, 2.4)
        keyNode.eulerAngles = SCNVector3(-0.62, -0.42, 0)
        scene.rootNode.addChildNode(keyNode)

        let fill = SCNLight()
        fill.type = .omni
        fill.color = UIColor(red: 0.70, green: 0.78, blue: 1.0, alpha: 1)
        fill.intensity = 420
        fill.attenuationStartDistance = 1.5
        fill.attenuationEndDistance = 6
        let fillNode = SCNNode()
        fillNode.light = fill
        fillNode.position = SCNVector3(1.7, 1.6, 1.9)
        scene.rootNode.addChildNode(fillNode)

        let rim = SCNLight()
        rim.type = .omni
        rim.color = UIColor(red: 1.0, green: 0.55, blue: 0.55, alpha: 1)
        rim.intensity = 560
        rim.attenuationStartDistance = 1.0
        rim.attenuationEndDistance = 6
        let rimNode = SCNNode()
        rimNode.light = rim
        rimNode.position = SCNVector3(0, 2.0, -2.3)
        scene.rootNode.addChildNode(rimNode)
    }

    // MARK: Aplicar selección

    func setAutoRotate(_ on: Bool) {
        if on {
            if character.action(forKey: "spin") == nil {
                let spin = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 24)
                character.runAction(.repeatForever(spin), forKey: "spin")
            }
        } else {
            character.removeAction(forKey: "spin")
        }
    }

    func apply(_ selection: [String: WardrobeItem]) {
        var shirt = UIColor(red: 0.20, green: 0.20, blue: 0.23, alpha: 1)
        var pants = UIColor(red: 0.16, green: 0.18, blue: 0.24, alpha: 1)
        var shoes = UIColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1)
        var hair = UIColor(red: 0.13, green: 0.10, blue: 0.09, alpha: 1)
        var hat: UIColor? = nil
        var mask: UIColor? = nil
        var makeup: UIColor? = nil

        // traje completo: pinta las tres piezas base
        for key in ["tailor", "bundle", "set", "outfit", "suite"] {
            if let outfit = selection[key] {
                shirt = WardrobePalette.color(outfit.identity)
                pants = WardrobePalette.accent(outfit.identity)
                shoes = WardrobePalette.color(outfit.identity)
                break
            }
        }
        if let s = selection["shirt"] ?? selection["top"] {
            shirt = WardrobePalette.color(s.identity)
        }
        if let p = selection["pants"] ?? selection["bottom"] {
            pants = WardrobePalette.color(p.identity)
        }
        if let sh = selection["shoe"] ?? selection["shoes"] {
            shoes = WardrobePalette.color(sh.identity)
        }
        if let h = selection["hair"] { hair = WardrobePalette.color(h.identity) }
        if let h = selection["hat"] ?? selection["head"] { hat = WardrobePalette.color(h.identity) }
        if let m = selection["mask"] { mask = WardrobePalette.color(m.identity) }
        if let f = selection["face"] ?? selection["makeup"] {
            makeup = WardrobePalette.accent(f.identity)
        }

        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.26

        mats["shirt"]?.diffuse.contents = shirt
        mats["pants"]?.diffuse.contents = pants
        mats["shoe"]?.diffuse.contents = shoes
        mats["hair"]?.diffuse.contents = hair

        if let hatColor = hat {
            mats["hat"]?.diffuse.contents = hatColor
            nodes["hat"]?.isHidden = false
            nodes["hatBrim"]?.isHidden = false
        } else {
            nodes["hat"]?.isHidden = true
            nodes["hatBrim"]?.isHidden = true
        }

        if let maskColor = mask {
            mats["mask"]?.diffuse.contents = maskColor
            nodes["mask"]?.isHidden = false
        } else {
            nodes["mask"]?.isHidden = true
        }

        if let makeupColor = makeup {
            mats["makeup"]?.diffuse.contents = makeupColor
            mats["makeup"]?.emission.contents = makeupColor.withAlphaComponent(0.30)
            nodes["makeup"]?.isHidden = false
        } else {
            nodes["makeup"]?.isHidden = true
        }

        SCNTransaction.commit()
    }
}
