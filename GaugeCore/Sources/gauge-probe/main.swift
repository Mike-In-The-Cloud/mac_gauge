import Foundation
import GaugeCore

print("gauge-probe scaffold")
print("CPU / RAM / GPU / fan readers are stubs — implement after hardware checks.")

do {
    _ = try CPUReader().read()
} catch {
    print("CPU: \(error)")
}

do {
    _ = try MemoryReader().read()
} catch {
    print("RAM: \(error)")
}

do {
    _ = try GPUReader().read()
} catch {
    print("GPU: \(error)")
}

do {
    _ = try FanReader().read()
} catch {
    print("Fan: \(error)")
}

let snapshot = await Sampler().sampleOnce()
print("Snapshot timestamp: \(snapshot.timestamp)")
