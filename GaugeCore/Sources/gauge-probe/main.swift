import Foundation
import IOKit
import GaugeCore

let fixtureDir = fixtureDirectory(from: CommandLine.arguments)
let text = [gpuSection(), fansSection(), readerSection(), powerSection()].joined(separator: "\n\n") + "\n"
print(text, terminator: "")

if let fixtureDir {
    do {
        try writeFixture(text, directory: fixtureDir)
    } catch {
        FileHandle.standardError.write(Data("gauge-probe: fixture write failed: \(error)\n".utf8))
        exit(1)
    }
}

func fixtureDirectory(from arguments: [String]) -> String? {
    let args = Array(arguments.dropFirst())
    var directory: String?
    var index = 0
    while index < args.count {
        if args[index] == "--fixture" {
            guard index + 1 < args.count else {
                FileHandle.standardError.write(Data("gauge-probe: --fixture requires a directory\n".utf8))
                exit(2)
            }
            directory = args[index + 1]
            index += 2
            continue
        }
        FileHandle.standardError.write(Data("gauge-probe: unknown argument \(args[index])\n".utf8))
        exit(2)
    }
    return directory
}

/// Named by model identifier, never the host name, so fixtures can be committed publicly.
func writeFixture(_ text: String, directory: String) throws {
    let os = ProcessInfo.processInfo.operatingSystemVersionString.replacingOccurrences(of: " ", with: "-")
    let folder = URL(fileURLWithPath: directory, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try Data(text.utf8).write(to: folder.appendingPathComponent("\(modelIdentifier())-\(os).txt"), options: .atomic)
}

/// `hw.model`, for example `Mac17,8`, or `Mac` when it can't be read.
func modelIdentifier() -> String {
    var size = 0
    guard sysctlbyname("hw.model", nil, &size, nil, 0) == 0, size > 0 else { return "Mac" }
    var buffer = [CChar](repeating: 0, count: size)
    guard sysctlbyname("hw.model", &buffer, &size, nil, 0) == 0 else { return "Mac" }
    return String(cString: buffer)
}

func gpuSection() -> String {
    var iterator: io_iterator_t = 0
    guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS
    else { return "GPU: not found" }
    defer { IOObjectRelease(iterator) }

    var lines: [String] = []
    var shown = 0
    var entry = IOIteratorNext(iterator)
    while entry != 0 {
        if let stats = performanceStatistics(entry) {
            for key in stats.keys.sorted() {
                lines.append("[\(shown)] \(key): \(formatStat(stats[key]!))")
            }
            shown += 1
        }
        IOObjectRelease(entry)
        entry = IOIteratorNext(iterator)
    }

    guard !lines.isEmpty else { return "GPU: not found" }
    return (["GPU"] + lines).joined(separator: "\n")
}

func performanceStatistics(_ entry: io_registry_entry_t) -> [String: Any]? {
    guard let property = IORegistryEntryCreateCFProperty(entry, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?
        .takeRetainedValue()
    else { return nil }

    if let stats = property as? [String: Any] {
        return stats
    }
    guard let dictionary = property as? NSDictionary else { return nil }
    var stats: [String: Any] = [:]
    for (key, value) in dictionary {
        guard let key = key as? String else { continue }
        stats[key] = value
    }
    return stats.isEmpty ? nil : stats
}

func formatStat(_ value: Any) -> String {
    let text: String
    if let number = value as? NSNumber {
        text = number.stringValue
    } else {
        text = String(describing: value)
    }
    return text.replacingOccurrences(of: "\n", with: " ")
}

func fansSection() -> String {
    var connection = SMCBridgeConnection(connect: 0)
    let opened = SMCBridgeOpen(&connection)
    defer { _ = SMCBridgeClose(&connection) }
    guard opened == 0 else {
        return "Fans: SMC open failed (\(ioReturn(opened)))"
    }

    var count: UInt32 = 0
    let counted = SMCBridgeKeyCount(&connection, &count)
    guard counted == 0 else {
        return "Fans: SMC key count failed (\(ioReturn(counted)))"
    }

    var lines = ["Fans"]
    for index in 0..<count {
        var keyBuf = [CChar](repeating: 0, count: 5)
        guard SMCBridgeKeyAtIndex(&connection, index, &keyBuf) == 0 else { continue }
        let name = String(cString: keyBuf)
        guard name.hasPrefix("F") else { continue }

        var key = [CChar](repeating: 0, count: 4)
        for (offset, byte) in name.utf8.prefix(4).enumerated() {
            key[offset] = CChar(bitPattern: byte)
        }
        var typeBuf = [CChar](repeating: 0, count: 5)
        var bytes = [UInt8](repeating: 0, count: 32)
        var size: UInt32 = 0
        let read = SMCBridgeReadKey(&connection, key, &typeBuf, &bytes, &size)
        guard read == 0 else {
            lines.append("\(name) read failed (\(ioReturn(read)))")
            continue
        }

        let type = String(cString: typeBuf).trimmingCharacters(in: .whitespaces)
        let payload = Array(bytes.prefix(Int(size)))
        let decoded = SMCDecode.value(type: type, bytes: payload)
        let shown = decoded.map { String($0) } ?? "nil"
        lines.append("\(name) \(type) \(shown)")
    }
    return lines.joined(separator: "\n")
}

func readerSection() -> String {
    [
        readLine("CPU") { try CPUReader().read() },
        readLine("RAM") { try MemoryReader().read() },
        readLine("GPU") { try GPUReader().read() },
        readLine("Fan") { try FanReader().read() },
    ].joined(separator: "\n")
}

func powerSection() -> String {
    let names = PowerReader.channelNames()
    var lines = ["IOReport channels (\(names.count))"] + names.map { "  \($0)" }
    if let clpc = PowerReader.clpcChannels() {
        lines.append("CLPC driver: \(clpc.bundle) id 0x\(String(clpc.driver, radix: 16))")
        if let channels = clpc.channels {
            for channel in channels {
                lines.append("  \(channel.rail.rawValue) 0x\(String(channel.reportID, radix: 16))")
            }
        } else {
            lines.append("  no CLPC keys for this driver and macOS release")
        }
    } else {
        lines.append("CLPC driver: not found")
    }

    // A baseline, a read that arms each rate, then the read that is printed.
    let reader = PowerReader()
    do {
        var sample = try reader.read()
        for _ in 0..<2 {
            Thread.sleep(forTimeInterval: 1)
            sample = try reader.read()
        }
        lines.append("CPU W: \(watts(sample.cpuWatts))")
        lines.append("GPU W: \(watts(sample.gpuWatts))")
        lines.append("ANE W: \(watts(sample.aneWatts))")
        lines.append("DRAM W: \(watts(sample.dramWatts))")
        lines.append("Package W: \(watts(sample.packageWatts))")
        lines.append("Battery W: \(watts(sample.batteryWatts))")
        lines.append("System W (PSTR): \(watts(sample.systemWatts))")
        lines.append("Adapter W (PDTR): \(watts(sample.adapterWatts))")
        if sample.cpuWatts == nil {
            lines.append("CPU W is nil: no CLPC keys for this Mac and the Energy Model counter did not advance")
        }
    } catch {
        lines.append("Power: \(error)")
    }
    return lines.joined(separator: "\n")
}

func watts(_ value: Double?) -> String {
    value.map { String(format: "%.2f", $0) } ?? "nil"
}

func readLine<T>(_ label: String, _ read: () throws -> T) -> String {
    do {
        return "\(label): \(try read())"
    } catch {
        return "\(label): \(error)"
    }
}

func ioReturn(_ code: Int32) -> String {
    String(format: "0x%08x", UInt32(bitPattern: code))
}
