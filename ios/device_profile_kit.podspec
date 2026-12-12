#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint device_profile_kit.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'device_profile_kit'
  s.version          = '1.4.0'
  s.summary          = 'Device capability tiers and live conditions for smooth Flutter apps.'
  s.description      = <<-DESC
Reads the device's capability, sorts it into a tier and watches thermal state, low power mode,
battery, network (and its quality), accessibility and memory warnings so the app can pick animations, effects,
media sizes and cache sizes.
                       DESC
  s.homepage         = 'https://github.com/Mohiuddin655-PUB/device_profile_kit'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Mohiuddin' => 'https://github.com/Mohiuddin655-PUB' }
  s.source           = { :path => '.' }
  s.source_files = 'device_profile_kit/Sources/device_profile_kit/**/*.swift'
  s.dependency 'Flutter'
  # The cellular generation, for the network quality estimate; it needs no permission.
  s.frameworks = 'CoreTelephony'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  # The disk-space reading is a required-reason API, declared in the privacy manifest.
  s.resource_bundles = {'device_profile_kit_privacy' => ['device_profile_kit/Sources/device_profile_kit/PrivacyInfo.xcprivacy']}
end
