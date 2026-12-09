import Foundation

public enum BodyRegion: String, CaseIterable, Codable, Identifiable {
    case neck, shoulders, chest, back, arms, forearms, hands, core, hips, thighs, lowerLegs

    public var id: String { rawValue }

    public var title: String {
        self == .lowerLegs ? "Lower legs" : rawValue.capitalized
    }
}

/// A muscle group that exercises can target and the 3D model can highlight.
/// Raw values must match the keys in `tools/muscle_map.json`.
public enum Muscle: String, CaseIterable, Codable, Identifiable {
    case sternocleidomastoid, scalenes, posteriorNeck
    case frontDeltoid, sideDeltoid, rearDeltoid, rotatorCuff
    case upperChest, lowerChest, pectoralisMinor, serratusAnterior
    case upperTraps, middleTraps, lowerTraps, lats, teresMajor, rhomboids, levatorScapulae, spinalErectors
    case biceps, brachialis, coracobrachialis, triceps
    case brachioradialis, wristFlexors, fingerFlexors, wristExtensors, fingerExtensors, pronators, supinator
    case handMuscles
    case rectusAbdominis, externalObliques, internalObliques, transverseAbdominis, quadratusLumborum
    case hipFlexors, gluteusMaximus, gluteusMedius, tensorFasciaeLatae, deepHipRotators
    case quadriceps, sartorius, adductors, hamstrings
    case gastrocnemius, soleus, tibialisAnterior, peroneals, deepCalf, toeExtensors

    public var id: String { rawValue }

    public var name: String { info.name }
    public var region: BodyRegion { info.region }
    /// What the muscle does, in everyday words.
    public var role: String { info.role }

    /// Deep muscles are hidden behind others, so the model has to be see-through to show them.
    public var isDeep: Bool {
        switch self {
        case .scalenes, .rotatorCuff, .pectoralisMinor, .rhomboids, .levatorScapulae, .spinalErectors,
             .brachialis, .coracobrachialis, .fingerFlexors, .pronators, .supinator, .internalObliques,
             .transverseAbdominis, .quadratusLumborum, .hipFlexors, .deepHipRotators, .deepCalf:
            return true
        default:
            return false
        }
    }

    private var info: (name: String, region: BodyRegion, role: String) {
        switch self {
        case .sternocleidomastoid: return ("Sternocleidomastoid", .neck, "Turns and bends the neck")
        case .scalenes: return ("Scalenes", .neck, "Bend the neck sideways and lift the ribs")
        case .posteriorNeck: return ("Back of neck", .neck, "Hold the head up and extend the neck")
        case .frontDeltoid: return ("Front deltoid", .shoulders, "Raises the arm forward and presses")
        case .sideDeltoid: return ("Side deltoid", .shoulders, "Raises the arm out to the side")
        case .rearDeltoid: return ("Rear deltoid", .shoulders, "Pulls the arm backward")
        case .rotatorCuff: return ("Rotator cuff", .shoulders, "Stabilizes and rotates the shoulder")
        case .upperChest: return ("Upper chest", .chest, "Presses and raises the arm up and across")
        case .lowerChest: return ("Mid and lower chest", .chest, "Brings the arm across the body and presses")
        case .pectoralisMinor: return ("Pectoralis minor", .chest, "Draws the shoulder blade forward and down")
        case .serratusAnterior: return ("Serratus anterior", .chest, "Wraps the shoulder blade around the ribs")
        case .upperTraps: return ("Upper traps", .back, "Shrugs and rotates the shoulder blade up")
        case .middleTraps: return ("Middle traps", .back, "Pulls the shoulder blades together")
        case .lowerTraps: return ("Lower traps", .back, "Pulls the shoulder blades down")
        case .lats: return ("Lats", .back, "Pull the arm down and toward the body")
        case .teresMajor: return ("Teres major", .back, "Helps the lats pull the arm down")
        case .rhomboids: return ("Rhomboids", .back, "Retract the shoulder blades")
        case .levatorScapulae: return ("Levator scapulae", .back, "Lifts the shoulder blade")
        case .spinalErectors: return ("Spinal erectors", .back, "Keep the spine upright")
        case .biceps: return ("Biceps", .arms, "Bends the elbow and turns the palm up")
        case .brachialis: return ("Brachialis", .arms, "Bends the elbow in any grip")
        case .coracobrachialis: return ("Coracobrachialis", .arms, "Draws the upper arm forward and in")
        case .triceps: return ("Triceps", .arms, "Straightens the elbow")
        case .brachioradialis: return ("Brachioradialis", .forearms, "Bends the elbow, strongest with thumb up")
        case .wristFlexors: return ("Wrist flexors", .forearms, "Curl the wrist toward the palm")
        case .fingerFlexors: return ("Finger flexors", .forearms, "Close the fingers and grip")
        case .wristExtensors: return ("Wrist extensors", .forearms, "Lift the back of the hand")
        case .fingerExtensors: return ("Finger extensors", .forearms, "Open the fingers and thumb")
        case .pronators: return ("Pronators", .forearms, "Turn the palm down")
        case .supinator: return ("Supinator", .forearms, "Turns the palm up")
        case .handMuscles: return ("Hand muscles", .hands, "Fine control of the thumb and little finger")
        case .rectusAbdominis: return ("Rectus abdominis", .core, "Curls the trunk forward")
        case .externalObliques: return ("External obliques", .core, "Rotate and side-bend the trunk")
        case .internalObliques: return ("Internal obliques", .core, "Rotate and brace the trunk")
        case .transverseAbdominis: return ("Transverse abdominis", .core, "Compresses and braces the midsection")
        case .quadratusLumborum: return ("Quadratus lumborum", .core, "Side-bends and stabilizes the low back")
        case .hipFlexors: return ("Hip flexors", .hips, "Lift the thigh toward the trunk")
        case .gluteusMaximus: return ("Gluteus maximus", .hips, "Extends the hip")
        case .gluteusMedius: return ("Gluteus medius and minimus", .hips, "Keeps the pelvis level and moves the leg out")
        case .tensorFasciaeLatae: return ("Tensor fasciae latae", .hips, "Helps lift and steady the hip")
        case .deepHipRotators: return ("Deep hip rotators", .hips, "Rotate the thigh outward")
        case .quadriceps: return ("Quadriceps", .thighs, "Straighten the knee")
        case .sartorius: return ("Sartorius", .thighs, "Crosses the leg over")
        case .adductors: return ("Adductors", .thighs, "Pull the legs together")
        case .hamstrings: return ("Hamstrings", .thighs, "Bend the knee and extend the hip")
        case .gastrocnemius: return ("Gastrocnemius", .lowerLegs, "Points the foot and helps bend the knee")
        case .soleus: return ("Soleus", .lowerLegs, "Points the foot with the knee bent")
        case .tibialisAnterior: return ("Tibialis anterior", .lowerLegs, "Lifts the foot")
        case .peroneals: return ("Peroneals", .lowerLegs, "Turn the sole outward and steady the ankle")
        case .deepCalf: return ("Deep calf", .lowerLegs, "Supports the arch and curls the toes")
        case .toeExtensors: return ("Toe extensors", .lowerLegs, "Lift the toes")
        }
    }
}
