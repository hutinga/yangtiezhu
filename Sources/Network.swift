import Foundation
import Darwin
import SystemConfiguration

struct Traffic {
    var received: UInt64
    var sent: UInt64
}

struct Monitor {
    private var previous: [UInt16: Traffic] = [:]
    private var timestamp: TimeInterval?
    private var devices = Set<String>()
    private var refresh: TimeInterval = -.infinity

    mutating func sample() -> (Double, Double)? {
        let now = ProcessInfo.processInfo.systemUptime
        if now >= refresh {
            let ports = (SCNetworkInterfaceCopyAll() as? [SCNetworkInterface]) ?? []
            devices = Set(ports.compactMap { port in
                guard let name = SCNetworkInterfaceGetBSDName(port) as String?,
                      name.hasPrefix("en") || name.hasPrefix("pdp_ip") || name.hasPrefix("ppp") else { return nil }
                return name
            })
            refresh = now + 10
        }
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var size = 0
        guard sysctl(&mib, 6, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 6, &buffer, &size, nil, 0) == 0 else { return nil }
        var current: [UInt16: Traffic] = [:]
        buffer.withUnsafeBytes { bytes in
            var offset = 0
            while offset + 4 <= size {
                let length = Int(bytes.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
                guard length >= 4, length <= size - offset else { break }
                defer { offset += length }
                guard bytes[offset + 3] == RTM_IFINFO2, length >= MemoryLayout<if_msghdr2>.size else { continue }
                let msg = bytes.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                guard msg.ifm_flags & IFF_UP != 0 else { continue }
                var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
                guard if_indextoname(UInt32(msg.ifm_index), &name) != nil else { continue }
                let bsd = String(cString: name)
                guard devices.contains(bsd) || (devices.isEmpty && bsd.hasPrefix("en")) else { continue }
                current[msg.ifm_index] = Traffic(received: msg.ifm_data.ifi_ibytes, sent: msg.ifm_data.ifi_obytes)
            }
        }
        defer { previous = current; timestamp = now }
        guard let last = timestamp, now > last, now - last < 5 else { return nil }
        var received = 0.0, sent = 0.0
        for (index, item) in current {
            guard let old = previous[index], item.received >= old.received, item.sent >= old.sent else { continue }
            received += Double(item.received - old.received)
            sent += Double(item.sent - old.sent)
        }
        return (received / (now - last), sent / (now - last))
    }
}
