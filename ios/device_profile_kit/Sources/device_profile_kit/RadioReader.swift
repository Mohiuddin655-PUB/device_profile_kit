import CoreTelephony
import Foundation

// The cellular generation; CoreTelephony gives it without any permission. It describes the radio even
// while Wi-Fi carries the traffic, so Dart uses it only while the network type is cellular.
enum RadioReader {
  // One instance for the app: each new one asks the telephony daemon again.
  private static let info = CTTelephonyNetworkInfo()

  static func generation() -> String {
    guard let techs = info.serviceCurrentRadioAccessTechnology, !techs.isEmpty else { return DeviceProfileKeys.generationUnknown }
    let dataTech = info.dataServiceIdentifier.flatMap { techs[$0] }
    return generation(of: dataTech ?? techs.values.first ?? "")
  }

  private static func generation(of tech: String) -> String {
    switch tech {
    case CTRadioAccessTechnologyGPRS, CTRadioAccessTechnologyEdge, CTRadioAccessTechnologyCDMA1x:
      return DeviceProfileKeys.generation2g
    case CTRadioAccessTechnologyWCDMA, CTRadioAccessTechnologyHSDPA, CTRadioAccessTechnologyHSUPA,
      CTRadioAccessTechnologyCDMAEVDORev0, CTRadioAccessTechnologyCDMAEVDORevA, CTRadioAccessTechnologyCDMAEVDORevB,
      CTRadioAccessTechnologyeHRPD:
      return DeviceProfileKeys.generation3g
    case CTRadioAccessTechnologyLTE:
      return DeviceProfileKeys.generation4g
    case CTRadioAccessTechnologyNRNSA, CTRadioAccessTechnologyNR:
      return DeviceProfileKeys.generation5g
    default:
      return DeviceProfileKeys.generationUnknown
    }
  }
}
