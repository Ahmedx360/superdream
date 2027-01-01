import Foundation
import simd

extension PersonalRescue {
  struct Fit {
    let layout: Layout
    let bones: [Joint]
    typealias Influence = (Int, Float)

    func ramp(_ start: Float, _ end: Float, _ x: Float) -> Float {
      PersonalFigure.ramp(start, end, x)
    }

    func row(_ entries: [Influence]) -> Skin {
      PersonalFigure.weights(entries)
    }

    // Angle and height are measured in the mounted skeleton's coordinate
    // system. Work on the same 1/768 grid as the stage, including UV seams.
    func grid(_ p: V) -> V { (p * 768 + 0.5).rounded(.down) / 768 }

    func groups(_ part: Part, weld: Bool) -> [([Int], Box)] {
      var links = PersonalFigure.Islands(part.vertices.count)
      for i in stride(from: 0, to: part.indices.count, by: 3) {
        let a = Int(part.indices[i])
        links.join(a, Int(part.indices[i + 1]))
        links.join(a, Int(part.indices[i + 2]))
      }
      if weld {
        var seam = [SIMD4<Float>: Int]()
        for (i, v) in part.vertices.enumerated() {
          // The two inside talons can occupy the same grid cell. Their
          // mirrored UV charts still identify the two separate feet.
          let foot = layout.id == 280 && v.point.y < layout.height * 0.2
          let key = SIMD4(grid(v.point), foot && v.uv.x < 0.5 ? 1 : 0)
          if let other = seam[key] { links.join(i, other) } else { seam[key] = i }
        }
      }
      return links.groups().map { indices in
        var box = Box()
        for i in indices { box.add(part.vertices[i].point) }
        return (indices, box)
      }
    }

    func tree(_ part: inout Part) throws {
      guard bones[0].name == "Pelvis", bones[2].name == "Head", bones[4].name == "Tip",
        bones[5].name == "RArm", bones[11].name == "LArm"
      else { throw badScene }
      let h = layout.height
      var covered = Set<Int>()
      for (indices, box) in groups(part, weld: false) {
        let limb = box.mid.x < 0 ? 5 : 11
        func blend(_ a: Int, _ b: Int, _ t: Float) -> Skin {
          row([(a, 1 - t), (b, t)])
        }
        for i in indices {
          let p = part.vertices[i].point / h
          let x = abs(p.x)
          let skin: Skin
          if box.low.y > h * 0.54 {
            skin = row([(2, 1)])
          } else if box.low.z < 0 {
            skin = blend(3, 4, ramp(0.058, 0.26, -p.z))
          } else if box.high.y < h * 0.26 {
            skin =
              p.y > 0.138
              ? blend(limb + 4, limb + 3, ramp(0.138, 0.224, p.y))
              : blend(limb + 5, limb + 4, ramp(0.036, 0.126, p.y))
          } else if max(box.high.x, -box.low.x) > h * 0.28 {
            if x < 0.14 {
              skin = blend(1, limb, ramp(0.065, 0.12, x))
            } else if x < 0.27 {
              skin = blend(limb, limb + 1, ramp(0.185, 0.244, x))
            } else {
              skin = blend(limb + 1, limb + 2, ramp(0.29, 1 / 3, x))
            }
          } else {
            skin =
              p.y > 0.52
              ? blend(1, 2, ramp(0.55, 0.63, p.y))
              : blend(0, 1, ramp(0.27, 0.425, p.y))
          }
          part.vertices[i].skin = skin
          covered.insert(Int(skin[0]))
        }
      }
      guard covered.count == bones.count else { throw incompatible }
    }

    func chick(_ part: Part, mouth: Part) throws -> Part {
      guard bones[2].name == "Head", bones[5].name == "Crest", bones[11].name == "Ruff0",
        bones[19].name == "RThigh", bones[25].name == "LThigh"
      else { throw badScene }
      let main = groups(part, weld: true)
      let bill = groups(mouth, weld: false).sorted { $0.1.mid.y > $1.1.mid.y }
      guard main.count == 5, bill.count == 3, bill[0].1.mid.y > bill[2].1.mid.y else {
        throw incompatible
      }
      // The dark seam between the two beak shells is carried by both
      // halves. Match shared positions to prevent a crack along the lip.
      var lips = [V: Skin]()
      for k in [1, 0, 2] {
        for i in bill[k].0 {
          let p = grid(mouth.vertices[i].point)
          let mobile = 1 - ramp(0.025, 0.058, abs(p.x) / layout.height)
          let lower = Float(k) * 0.5
          lips[p] = row([(2, 1 - mobile), (3, mobile * (1 - lower)), (4, mobile * lower)])
        }
      }
      enum Region { case head, neck, body, left, right }
      var seen = Set<Region>()
      var vertices = part.vertices
      for (indices, box) in main {
        let role: Region
        if box.high.y > layout.height * 0.8 {
          role = .head
        } else if box.low.y < layout.height * 0.05 {
          role = box.mid.x < 0 ? .right : .left
        } else if box.low.y > layout.height * 0.20 {
          role = .neck
        } else {
          role = .body
        }
        guard seen.insert(role).inserted else { throw incompatible }
        for i in indices {
          let p = grid(vertices[i].point)
          let q = p / layout.height
          let x = abs(q.x)
          let y = q.y
          let z = q.z
          switch role {
          case .head:
            let lift = ramp(0.69, 0.76, y)
            let side = ramp(0.058, 0.107, x) * ramp(0.733, 0.803, y)
            let flame = ramp(0.795, 0.905, y) * (1 - side)
            vertices[i].skin =
              lips[p]
              ?? row([
                (2, 1 - lift), (5, lift * (1 - side - flame)),
                (6, lift * flame), (p.x < 0 ? 7 : 8, lift * side),
              ])
          case .neck:
            let delta = SIMD2(p.x, p.z - bones[0].point.z)
            let radius = simd_length(delta) / layout.height
            let loose = ramp(0.105, 0.195, radius)
            let angle = (atan2(delta.x, delta.y) * 4 / .pi + 8).truncatingRemainder(dividingBy: 8)
            let a = Int(angle)
            let t = angle - Float(a)
            let neck = 0.37 * ramp(0.28, 0.365, y)
            vertices[i].skin = row([
              (1, (1 - loose) * (1 - neck)), (2, (1 - loose) * neck),
              (11 + a, loose * (1 - t)), (11 + (a + 1) % 8, loose * t),
            ])
          case .body:
            let fan = ramp(0.10, 0.218, -z) * (0.64 + 0.36 * ramp(0.13, 0.23, y))
            let tip = ramp(0.185, 0.25, -z)
            let chest = ramp(0.165, 0.29, y) * (1 - ramp(0.055, 0.16, -z))
            vertices[i].skin = row([
              (0, (1 - fan) * (1 - chest)), (1, (1 - fan) * chest),
              (9, fan * (1 - tip)), (10, fan * tip),
            ])
          case .left, .right:
            let leg = role == .right ? 19 : 25
            let thigh = ramp(0.117, 0.142, y)
            let ankle =
              y >= 0.073
              ? 1 : ramp(0.04, 0.073, y) * ramp(-0.105, -0.074, z) * (1 - ramp(-0.03, -0.007, z))
            let lateral = (p.x - bones[leg + 2].point.x) * (role == .right ? -1 : 1) / layout.height
            let digit = abs(lateral) < 0.032 ? 1 : (lateral > 0 ? 2 : 0)
            let flex =
              digit == 1 ? ramp(-0.003, 0.06, z) : ramp(0.015, 0.077, z + 0.6 * abs(lateral))
            vertices[i].skin = row([
              (leg, thigh), (leg + 1, (1 - thigh) * ankle),
              (leg + 2, (1 - ankle) * (1 - flex)), (leg + 3 + digit, (1 - ankle) * flex),
            ])
          }
        }
      }
      var faces = part.indices
      let offset = UInt32(vertices.count)
      for var vertex in mouth.vertices {
        guard let skin = lips[grid(vertex.point)] else { throw incompatible }
        vertex.skin = skin
        vertices.append(vertex)
      }
      faces.append(contentsOf: mouth.indices.map { $0 + offset })
      return Part(vertices: vertices, indices: faces, skinned: true, texture: part.texture)
    }

    func fin(_ part: inout Part) throws {
      guard bones[2].name == "Head", bones[5].name == "Crest", bones[11].name == "RGill",
        bones[21].name == "LGill"
      else { throw badScene }
      let groups = groups(part, weld: true).sorted { $0.1.high.y > $1.1.high.y }
      guard groups.count == 2, groups[0].1.low.y > 0, groups[1].1.low.y < 0.01 else {
        throw incompatible
      }
      for (index, group) in groups.enumerated() {
        for i in group.0 {
          let p = grid(part.vertices[i].point) / layout.height
          let x = abs(p.x)
          let y = p.y
          let z = p.z
          let side = p.x > 0 ? 21 : 11
          var pairs = [Influence]()
          var remaining: Float = 1
          func bind(_ bone: Int, _ t: Float = 1) {
            pairs.append((bone, remaining * t))
            remaining *= 1 - t
          }
          if index == 0 {
            if y > 0.62 && x < 0.033 {
              bind(7, ramp(0.82, 0.97, y))
              bind(6, ramp(0.69, 0.835, y))
              bind(5, ramp(0.615, 0.75, y))
            } else if x > 0.207 {
              // Split the tips at the two notches and keep one cheek pad.
              if y > 0.417 {
                bind(side + 1, ramp(0.283, 0.352, x + 0.70 * (y - 0.417)) * ramp(0.245, 0.303, x))
              } else if y < 0.331 {
                bind(side + 3, ramp(0.254, 0.332, x + 0.90 * (0.331 - y)) * ramp(0.226, 0.268, x))
              } else {
                bind(side + 2, ramp(0.29, 0.35, x))
              }
              bind(side, ramp(0.218, 0.281, x))
            } else if y < 0.397 {
              let tongue =
                ramp(0.254, 0.296, y) * (1 - ramp(0.347, 0.392, z))
                * ramp(0.224, 0.305, z) * (1 - ramp(0.082, 0.155, x))
              bind(4, tongue)
              bind(3, (1 - ramp(0.307, 0.367, y)) * ramp(0.247, 0.382, z))
            }
            bind(2)
          } else if z < -0.083 {
            let extensionZ = 0.19 * (y - 0.161) - z
            bind(10, ramp(0.322, 0.49, extensionZ))
            bind(9, ramp(0.17, 0.316, extensionZ))
            bind(8, ramp(0.091, 0.144, -z))
            bind(0)
          } else {
            let front = z > 0.103
            let socket: Float = front ? 0.21 : -0.01
            let distance = simd_length(SIMD2(max(0, 0.109 - x), z - socket))
            let height = y + 0.77 * max(0, distance - 0.03)
            let limb =
              (1 - ramp(0.053, 0.183, height)) * ramp(0.021, 0.074, x)
              * ramp(0, 0.069, abs(z - 0.103))
            let joint = side + (front ? 4 : 7)
            remaining = limb
            bind(joint + 2, 1 - ramp(0.016, 0.082, y))
            bind(joint + 1, 1 - ramp(0.049, 0.153, y))
            bind(joint)
            remaining = 1 - limb
            bind(1, ramp(0.024, 0.182, z))
            bind(0)
          }
          part.vertices[i].skin = row(pairs)
        }
      }
    }
  }
}
