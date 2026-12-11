//
//  AlokSceneView.swift — visor 3D con la malla REAL de Alok
//
//  Nada de primitivas: la geometría sale de alok.corvmesh, convertido del alok.fbx
//  original (7 mallas, 34.020 vértices, 11.340 triángulos: cuerpo, pelo, gafas,
//  cristales, chaqueta, pantalón y botas) con sus texturas reales.
//
//  Al elegir una prenda, la parte del cuerpo que le corresponde se recolorea en el
//  sitio conservando el detalle de la textura (ver AlokTextureCache.colorize). Las
//  piezas que el modelo no trae —gorro, mascarilla, maquillaje— se montan como
//  accesorios dimensionados a partir de la caja real de la cabeza, así que quedan
//  pegados al personaje y no flotando.
//
import SwiftUI
import SceneKit
import UIKit

struct AlokSceneView: UIViewRepresentable {

    /// Ranura (`part`) -> prenda elegida. Vacío = personaje con su ropa original.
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
        view.rendersContinuously = true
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

    /// Mismo ID -> mismo color, siempre. Los ids conocidos conservan su tono de juego.
    static func color(_ identity: String) -> UIColor {
        let id = identity.lowercased()
        if id.contains("idol54")     { return UIColor(red: 0.40, green: 0.17, blue: 0.62, alpha: 1) }
        if id.contains("blackdress") || id.contains("black") {
            return UIColor(red: 0.12, green: 0.12, blue: 0.15, alpha: 1)
        }
        if id.contains("white")      { return UIColor(red: 0.93, green: 0.93, blue: 0.95, alpha: 1) }
        if id.contains("gold")       { return UIColor(red: 0.82, green: 0.66, blue: 0.24, alpha: 1) }
        if id.contains("red")        { return UIColor(red: 0.76, green: 0.10, blue: 0.18, alpha: 1) }
        if id.contains("blue")       { return UIColor(red: 0.16, green: 0.36, blue: 0.88, alpha: 1) }
        if id.contains("green")      { return UIColor(red: 0.12, green: 0.66, blue: 0.32, alpha: 1) }
        if id.contains("silver")     { return UIColor(red: 0.72, green: 0.75, blue: 0.80, alpha: 1) }
        let h = hash(identity)
        let hue = CGFloat(h % 360) / 360.0
        return UIColor(hue: hue, saturation: 0.55, brightness: 0.85, alpha: 1)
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
    private let targetNode = SCNNode()

    private var meshNodes: [(node: SCNNode, key: String)] = []
    private var materials: [String: SCNMaterial] = [:]
    private var loaded = false
    private var loadError: String?

    // métricas reales sacadas de la malla
    private var headTop: Float = 1.80
    private var headRadius: Float = 0.125
    private var headCenterZ: Float = 0.0
    private var faceZ: Float = 0.12
    private var headCenterY: Float = 1.62

    // accesorios
    private var hatNode: SCNNode?
    private var hatBrim: SCNNode?
    private var maskNode: SCNNode?
    private var makeupNode: SCNNode?

    private let tintQueue = DispatchQueue(label: "corv.alok.tint", qos: .userInitiated)
    private var generation = 0
    private var lastSignature = ""

    init() {
        buildEnvironment()
        buildCamera()
        buildLights()
        buildModel()
        buildAccessories()
        apply([:])
    }

    // MARK: Construcción

    private static func backdropImage() -> UIImage? {
        let size = CGSize(width: 16, height: 256)
        let top = UIColor(red: 0.105, green: 0.115, blue: 0.155, alpha: 1)
        let bottom = UIColor(red: 0.028, green: 0.028, blue: 0.038, alpha: 1)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [top.cgColor, bottom.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: colors,
                                         locations: [0, 1]) {
                ctx.cgContext.drawLinearGradient(gradient,
                                                 start: .zero,
                                                 end: CGPoint(x: 0, y: size.height),
                                                 options: [])
            }
        }
    }

    private func buildEnvironment() {
        scene.rootNode.addChildNode(character)

        // Fondo propio del visor: si SceneKit no dibuja, el hueco de la tarjeta
        // se ve como el degradado de SwiftUI; con este plano, un render vivo se
        // nota al instante (y el personaje gana contraste).
        if let backdrop = AlokRig.backdropImage() {
            let plane = SCNPlane(width: 9, height: 9)
            let mat = SCNMaterial()
            mat.lightingModel = .constant
            mat.diffuse.contents = backdrop
            mat.isDoubleSided = true
            plane.firstMaterial = mat
            let node = SCNNode(geometry: plane)
            node.position = SCNVector3(0, 1.05, -1.9)
            scene.rootNode.addChildNode(node)
        }

        let floorGeo = SCNCylinder(radius: 0.86, height: 0.016)
        floorGeo.radialSegmentCount = 72
        let floorMat = SCNMaterial()
        floorMat.lightingModel = .physicallyBased
        floorMat.diffuse.contents = UIColor(red: 0.075, green: 0.078, blue: 0.095, alpha: 1)
        floorMat.metalness.contents = 0.55
        floorMat.roughness.contents = 0.38
        let floor = SCNNode(geometry: floorGeo)
        floor.position = SCNVector3(0, -0.010, 0)
        scene.rootNode.addChildNode(floor)

        let ringGeo = SCNTorus(ringRadius: 0.46, pipeRadius: 0.0035)
        ringGeo.ringSegmentCount = 96
        let ringMat = SCNMaterial()
        ringMat.lightingModel = .constant
        ringMat.diffuse.contents = UIColor(red: 0.851, green: 0.114, blue: 0.180, alpha: 0.9)
        ringMat.emission.contents = UIColor(red: 0.851, green: 0.114, blue: 0.180, alpha: 1)
        let ring = SCNNode(geometry: ringGeo)
        ring.position = SCNVector3(0, 0.002, 0)
        ring.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
        scene.rootNode.addChildNode(ring)
    }

    private func buildCamera() {
        let cam = SCNCamera()
        cam.fieldOfView = 32
        cam.zNear = 0.05
        cam.zFar = 40
        // Sin HDR/bloom: en iOS 26 el bloom sobre el aro emisivo lo quemaba a
        // blanco y se comía el contraste del personaje.
        cam.wantsHDR = false
        cam.wantsExposureAdaptation = false
        cameraNode.camera = cam
        cameraNode.position = SCNVector3(0, 1.04, 3.55)

        targetNode.position = SCNVector3(0, 0.94, 0)
        scene.rootNode.addChildNode(targetNode)
        cameraNode.constraints = [SCNLookAtConstraint(target: targetNode)]
        scene.rootNode.addChildNode(cameraNode)
    }

    /// Encuadra la cámara con la caja real de la malla: si el modelo cambia de
    /// escala o de pivote, sigue entrando entero en el visor.
    private func frameModel(_ meshes: [AlokMesh]) {
        var lo = SCNVector3(Float.greatestFiniteMagnitude,
                            Float.greatestFiniteMagnitude,
                            Float.greatestFiniteMagnitude)
        var hi = SCNVector3(-Float.greatestFiniteMagnitude,
                            -Float.greatestFiniteMagnitude,
                            -Float.greatestFiniteMagnitude)
        for m in meshes {
            lo = SCNVector3(Swift.min(lo.x, m.boundsMin.x),
                            Swift.min(lo.y, m.boundsMin.y),
                            Swift.min(lo.z, m.boundsMin.z))
            hi = SCNVector3(Swift.max(hi.x, m.boundsMax.x),
                            Swift.max(hi.y, m.boundsMax.y),
                            Swift.max(hi.z, m.boundsMax.z))
        }
        guard lo.x.isFinite, hi.y.isFinite, hi.y > lo.y else { return }

        let center = SCNVector3((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2)
        let height = Swift.max(0.6, hi.y - lo.y)
        let fov = Double(cameraNode.camera?.fieldOfView ?? 32) * Double.pi / 180
        let distance = (Double(height) * 1.20) / (2 * tan(fov / 2))

        targetNode.position = center
        cameraNode.position = SCNVector3(center.x,
                                         center.y + height * 0.02,
                                         center.z + Float(Swift.max(2.4, distance)))
    }

    private func buildLights() {
        // ambiente alto: las texturas del modelo son oscuras de origen
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.color = UIColor(red: 0.62, green: 0.66, blue: 0.78, alpha: 1)
        ambient.intensity = 430
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        let key = SCNLight()
        key.type = .directional
        key.color = UIColor(red: 1.0, green: 0.98, blue: 0.94, alpha: 1)
        key.intensity = 1250
        key.castsShadow = true
        key.shadowMode = .deferred
        key.shadowSampleCount = 16
        key.shadowRadius = 6
        key.shadowColor = UIColor(white: 0, alpha: 0.55)
        key.orthographicScale = 2.6
        key.shadowMapSize = CGSize(width: 2048, height: 2048)
        let keyNode = SCNNode()
        keyNode.light = key
        keyNode.position = SCNVector3(-1.9, 3.4, 2.6)
        keyNode.eulerAngles = SCNVector3(-0.66, -0.48, 0)
        scene.rootNode.addChildNode(keyNode)

        let fill = SCNLight()
        fill.type = .omni
        fill.color = UIColor(red: 0.72, green: 0.80, blue: 1.0, alpha: 1)
        fill.intensity = 620
        fill.attenuationStartDistance = 1.2
        fill.attenuationEndDistance = 7
        let fillNode = SCNNode()
        fillNode.light = fill
        fillNode.position = SCNVector3(2.0, 1.7, 2.1)
        scene.rootNode.addChildNode(fillNode)

        let rim = SCNLight()
        rim.type = .omni
        rim.color = UIColor(red: 1.0, green: 0.34, blue: 0.38, alpha: 1)
        rim.intensity = 900
        rim.attenuationStartDistance = 0.8
        rim.attenuationEndDistance = 6
        let rimNode = SCNNode()
        rimNode.light = rim
        rimNode.position = SCNVector3(-0.4, 1.9, -2.4)
        scene.rootNode.addChildNode(rimNode)

        let top = SCNLight()
        top.type = .omni
        top.color = UIColor(red: 1.0, green: 0.95, blue: 0.85, alpha: 1)
        top.intensity = 420
        top.attenuationStartDistance = 0.6
        top.attenuationEndDistance = 5
        let topNode = SCNNode()
        topNode.light = top
        topNode.position = SCNVector3(0.2, 3.0, 0.9)
        scene.rootNode.addChildNode(topNode)
    }

    private func buildModel() {
        switch AlokModel.shared {
        case .failure(let error):
            loadError = error.localizedDescription
            // sin malla no hay visor: se deja el escenario vacío y el error queda en el log
            print("[Alok] \(error.localizedDescription)")
            return
        case .success(let meshes):
            for mesh in meshes {
                let slot = materialKey(for: mesh)
                let node = SCNNode(geometry: geometry(for: mesh, key: slot))
                node.name = mesh.name
                character.addChildNode(node)
                meshNodes.append((node, slot))

                if mesh.texture == "rambut" {
                    headTop = mesh.boundsMax.y
                    headRadius = max(0.08, (mesh.boundsMax.x - mesh.boundsMin.x) / 2)
                    headCenterZ = (mesh.boundsMax.z + mesh.boundsMin.z) / 2
                    headCenterY = (mesh.boundsMax.y + mesh.boundsMin.y) / 2
                    // La cara está en +Z (verificado rasterizando la malla con cada malla
                    // en un color: las gafas y los cristales caen sobre los ojos, y las
                    // botas apuntan a +Z). El pelo da el centro y el radio de la cabeza.
                    faceZ = headCenterZ + headRadius * 1.25
                }
            }
            loaded = true
            // El modelo ya mira a +Z, que es donde está la cámara: no se gira nada.
            // (Girarlo π enseñaba la espalda del abrigo.)
            character.eulerAngles = SCNVector3(0, 0, 0)
            frameModel(meshes)
            print("[Alok] \(AlokModel.describe)")
        }
    }

    /// Las gafas y sus cristales comparten textura pero no material: el cristal es
    /// translúcido y el armazón no. Se separan con una clave propia.
    private func materialKey(for mesh: AlokMesh) -> String {
        mesh.name.lowercased().contains("lensa") ? "\(mesh.texture).lens" : mesh.texture
    }

    private func geometry(for mesh: AlokMesh, key: String) -> SCNGeometry {
        let vSource = SCNGeometrySource(vertices: mesh.positions)
        let nSource = SCNGeometrySource(normals: mesh.normals)
        let tSource = SCNGeometrySource(textureCoordinates: mesh.uvs)
        let element = SCNGeometryElement(indices: mesh.indices, primitiveType: .triangles)
        let geo = SCNGeometry(sources: [vSource, nSource, tSource], elements: [element])
        geo.firstMaterial = material(for: mesh, key: key)
        return geo
    }

    private func material(for mesh: AlokMesh, key: String) -> SCNMaterial? {
        if let existing = materials[key] { return existing }

        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.isDoubleSided = true
        m.diffuse.contents = AlokTextureCache.shared.original(mesh.texture)
            ?? UIColor(white: 0.55, alpha: 1)

        switch mesh.texture {
        case "kulit":
            m.roughness.contents = 0.66
            m.metalness.contents = 0.0
        case "baju":
            m.roughness.contents = 0.54
            m.metalness.contents = 0.22
        case "celana":
            m.roughness.contents = 0.72
            m.metalness.contents = 0.08
        case "sepatu":
            m.roughness.contents = 0.42
            m.metalness.contents = 0.34
        case "rambut":
            m.roughness.contents = 0.78
            m.metalness.contents = 0.05
        case "kacamata":
            m.roughness.contents = 0.16
            m.metalness.contents = 0.92
        default:
            m.roughness.contents = 0.6
            m.metalness.contents = 0.1
        }

        if key.hasSuffix(".lens") {
            m.transparency = 0.42
            m.roughness.contents = 0.05
            m.metalness.contents = 0.10
            m.isDoubleSided = true
            m.writesToDepthBuffer = false
        }

        materials[key] = m
        return m
    }

    private func buildAccessories() {
        let capRadius = max(0.10, headRadius * 1.02)
        let capY = headTop - 0.030

        // gorra: media esfera achatada + visera
        let domeGeo = SCNSphere(radius: CGFloat(capRadius))
        domeGeo.segmentCount = 40
        let dome = SCNNode(geometry: domeGeo)
        dome.scale = SCNVector3(1.0, 0.52, 1.02)
        dome.position = SCNVector3(0, capY, headCenterZ)

        let brimGeo = SCNBox(width: CGFloat(capRadius * 1.42),
                             height: 0.010,
                             length: CGFloat(capRadius * 0.95),
                             chamferRadius: 0.008)
        let brim = SCNNode(geometry: brimGeo)
        brim.position = SCNVector3(0, capY - 0.022, headCenterZ + capRadius * 0.72)

        let hatRoot = SCNNode()
        hatRoot.addChildNode(dome)
        hatRoot.addChildNode(brim)
        hatRoot.isHidden = true
        character.addChildNode(hatRoot)
        hatNode = hatRoot
        hatBrim = brim

        // mascarilla: elipsoide achatado sobre la mitad inferior de la cara (+Z)
        let maskGeo = SCNSphere(radius: CGFloat(capRadius * 0.92))
        maskGeo.segmentCount = 32
        let mask = SCNNode(geometry: maskGeo)
        mask.scale = SCNVector3(1.0, 0.52, 0.52)
        mask.position = SCNVector3(0, headCenterY - 0.075, faceZ - 0.030)
        mask.isHidden = true
        character.addChildNode(mask)
        maskNode = mask

        // maquillaje: banda fina a la altura de los ojos
        let makeGeo = SCNBox(width: CGFloat(capRadius * 1.55),
                             height: 0.024,
                             length: 0.012,
                             chamferRadius: 0.006)
        let make = SCNNode(geometry: makeGeo)
        make.position = SCNVector3(0, headCenterY - 0.052, faceZ + 0.004)
        make.isHidden = true
        character.addChildNode(make)
        makeupNode = make

        for m in [dome, brim, mask, make] {
            m.geometry?.firstMaterial = accessoryMaterial()
        }
    }

    private func accessoryMaterial() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = UIColor(red: 0.85, green: 0.12, blue: 0.18, alpha: 1)
        m.roughness.contents = 0.34
        m.metalness.contents = 0.35
        m.isDoubleSided = true
        return m
    }

    // MARK: Aplicar selección

    func setAutoRotate(_ on: Bool) {
        if on {
            if character.action(forKey: "spin") == nil {
                let spin = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 26)
                character.runAction(.repeatForever(spin), forKey: "spin")
            }
        } else {
            character.removeAction(forKey: "spin")
        }
    }

    /// Ranura -> texturas que hay que recolorear.
    private func tints(for selection: [String: WardrobeItem]) -> [String: UIColor] {
        var map: [String: UIColor] = [:]

        // primero el traje completo, luego las piezas sueltas mandan sobre él
        for (part, item) in selection {
            switch part {
            case "tailor", "bundle", "set", "outfit", "suite", "suit":
                let c = WardrobePalette.color(item.identity)
                map["baju"] = c
                map["celana"] = c
                map["sepatu"] = c
            default:
                break
            }
        }
        for (part, item) in selection {
            let c = WardrobePalette.color(item.identity)
            switch part {
            case "shirt", "top", "tshirt", "jacket", "coat", "vest":
                map["baju"] = c
            case "pants", "bottom", "shorts", "skirt":
                map["celana"] = c
            case "shoe", "shoes", "boots", "sneaker", "footwear":
                map["sepatu"] = c
            case "hair":
                map["rambut"] = c
            default:
                break
            }
        }
        return map
    }

    func apply(_ selection: [String: WardrobeItem]) {
        guard loaded else { return }

        let signature = selection.map { "\($0.key)=\($0.value.id)" }
            .sorted()
            .joined(separator: "|")
        guard signature != lastSignature else { return }
        lastSignature = signature

        let map = tints(for: selection)
        generation += 1
        let token = generation

        let hat = selection["hat"] ?? selection["head"] ?? selection["helmet"] ?? selection["cap"]
        let mask = selection["mask"] ?? selection["facemask"]
        let makeup = selection["face"] ?? selection["faces"] ?? selection["makeup"] ?? selection["paint"]

        // accesorios (baratos: solo se mueven/colorean)
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.22
        hatNode?.isHidden = (hat == nil)
        maskNode?.isHidden = (mask == nil)
        makeupNode?.isHidden = (makeup == nil)
        if let hat, let mat = hatNode?.childNodes.first?.geometry?.firstMaterial {
            mat.diffuse.contents = WardrobePalette.color(hat.identity)
            hatBrim?.geometry?.firstMaterial?.diffuse.contents = WardrobePalette.accent(hat.identity)
        }
        if let mask {
            maskNode?.geometry?.firstMaterial?.diffuse.contents = WardrobePalette.color(mask.identity)
        }
        if let makeup {
            let c = WardrobePalette.accent(makeup.identity)
            if let mat = makeupNode?.geometry?.firstMaterial {
                mat.diffuse.contents = c
                mat.emission.contents = c
            }
        }
        SCNTransaction.commit()

        // texturas: si no hay nada elegido se usan las originales (sin coste)
        if map.isEmpty {
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.20
            for entry in meshNodes {
                guard let mat = materials[entry.key],
                      let img = AlokTextureCache.shared.original(entry.key) else { continue }
                mat.diffuse.contents = img
            }
            SCNTransaction.commit()
            return
        }

        let nodes = meshNodes
        tintQueue.async { [weak self] in
            var images: [String: UIImage] = [:]
            for (key, color) in map {
                if let img = AlokTextureCache.shared.image(key, tint: color) { images[key] = img }
            }
            DispatchQueue.main.async {
                guard let self, self.generation == token else { return }
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.18
                for entry in nodes {
                    guard let mat = self.materials[entry.key],
                          let img = images[entry.key] ?? AlokTextureCache.shared.original(entry.key) else { continue }
                    mat.diffuse.contents = img
                }
                SCNTransaction.commit()
            }
        }
    }
}
