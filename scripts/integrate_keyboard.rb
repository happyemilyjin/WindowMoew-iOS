require 'xcodeproj'
require 'pathname'
root = Pathname.new(__dir__).parent
project_path = root.join('mobile/ios/PocketPal.xcodeproj')
project = Xcodeproj::Project.open(project_path)
app = project.targets.find { |t| t.name == 'PocketPal' }
keyboard = project.targets.find { |t| t.name == 'MoewKeyboard' } || project.new_target(:app_extension, 'MoewKeyboard', :ios, '17.0')
group = project.main_group.find_subpath('WindowMoewKeyboard', true)
['Shared/PawState.swift', 'Shared/MoewView.swift', 'Shared/MoewModelStore.swift', 'Keyboard/KeyboardViewController.swift', 'Keyboard/KeyboardAI.swift', 'Keyboard/QwenRunner.mm'].each do |source|
  path = root.join('ios', source).relative_path_from(root.join('mobile/ios')).to_s
  ref = group.files.find { |f| f.path == path } || group.new_file(path)
  keyboard.source_build_phase.add_file_reference(ref, true)
end
['PocketPal/MoewModelDownload.swift', 'PocketPal/MoewModelDownloadBridge.m'].each do |source|
  ref = project.main_group.find_subpath(source, false) || project.main_group.new_file(source)
  app.source_build_phase.add_file_reference(ref, true)
end
shared_model_path = root.join('ios/Shared/MoewModelStore.swift').relative_path_from(root.join('mobile/ios')).to_s
shared_model_ref = group.files.find { |f| f.path == shared_model_path } || group.new_file(shared_model_path)
app.source_build_phase.add_file_reference(shared_model_ref, true)
keyboard.build_configurations.each do |config|
  config.build_settings.merge!({
    'PRODUCT_BUNDLE_IDENTIFIER' => 'com.windowmoew.app.keyboard',
    'PRODUCT_NAME' => '$(TARGET_NAME)',
    'CURRENT_PROJECT_VERSION' => app.build_configurations.find { |c| c.name == config.name }.build_settings['CURRENT_PROJECT_VERSION'],
    'MARKETING_VERSION' => app.build_configurations.find { |c| c.name == config.name }.build_settings['MARKETING_VERSION'],
    'PRODUCT_MODULE_NAME' => 'MoewKeyboard',
    'INFOPLIST_FILE' => '../../ios/Keyboard/Info.plist',
    'SWIFT_VERSION' => '5.0',
    'SWIFT_OBJC_BRIDGING_HEADER' => '../../ios/Keyboard/Keyboard-Bridging-Header.h',
    'CLANG_CXX_LANGUAGE_STANDARD' => 'c++20',
    'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/../../Frameworks'],
    'APPLICATION_EXTENSION_API_ONLY' => 'YES',
    'TARGETED_DEVICE_FAMILY' => '1,2',
    'SKIP_INSTALL' => 'YES',
    'CODE_SIGN_STYLE' => 'Automatic',
    'CODE_SIGN_ENTITLEMENTS' => '../../ios/Keyboard/MoewKeyboard.entitlements'
  })
end
framework_path = 'node_modules/llama.rn/ios/rnllama.xcframework'
framework_relative = '../' + framework_path
framework = project.frameworks_group.files.find { |f| f.path == framework_relative } || project.frameworks_group.new_file(framework_relative)
keyboard.frameworks_build_phase.add_file_reference(framework, true)
%w[Accelerate Metal MetalKit].each { |name| keyboard.add_system_framework(name) }
keyboard.add_system_library('c++')
model_path = '../../ios/Models/Qwen_Qwen3-0.6B-Q4_K_M.gguf'
model_ref = group.files.find { |f| f.path == model_path }
if root.join('ios/Models/Qwen_Qwen3-0.6B-Q4_K_M.gguf').exist?
  model_ref ||= group.new_file(model_path)
  keyboard.resources_build_phase.add_file_reference(model_ref, true)
elsif model_ref
  model_ref.remove_from_project
end
root.join('ios/Models').glob('*.txt').each do |notice|
  path = notice.relative_path_from(root.join('mobile/ios')).to_s
  ref = group.files.find { |f| f.path == path } || group.new_file(path)
  keyboard.resources_build_phase.add_file_reference(ref, true)
end
app.add_dependency(keyboard) unless app.dependencies.any? { |d| d.target == keyboard }
embed = app.copy_files_build_phases.find { |p| p.name == 'Embed App Extensions' } || app.new_copy_files_build_phase('Embed App Extensions')
embed.dst_subfolder_spec = '13'
# Embed before scripts that read Info.plist to avoid an Xcode dependency cycle.
app.build_phases.delete(embed)
app.build_phases.unshift(embed)
build_file = embed.add_file_reference(keyboard.product_reference, true)
build_file.settings = {'ATTRIBUTES' => ['RemoveHeadersOnCopy']}
# The source repository's Firebase configuration is deliberately not distributed.
# This fork can build and run local inference without that optional service.
project.files.select { |f| f.path == 'GoogleService-Info.plist' }.each(&:remove_from_project)
project.targets.each do |target|
  target.build_configurations.each do |config|
    if target == app
      config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.windowmoew.app'
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '17.0'
      config.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'PocketPal/PocketPal.entitlements'
    end
  end
end
# Preserve the user's team and remove upstream manual provisioning requirements.
selected_team = [app, keyboard].flat_map(&:build_configurations)
  .map { |config| config.build_settings['DEVELOPMENT_TEAM'] }
  .find { |team| team && !team.empty? }
[app, keyboard].each do |target|
  target.build_configurations.each do |config|
    settings = config.build_settings
    settings.keys.grep(/\A(?:PROVISIONING_PROFILE|CODE_SIGN_STYLE|CODE_SIGN_IDENTITY)(?:\z|_|\[)/).each { |key| settings.delete(key) }
    settings['CODE_SIGN_STYLE'] = 'Automatic'
    settings['CODE_SIGN_IDENTITY'] = 'Apple Development'
    settings['CODE_SIGN_IDENTITY[sdk=iphoneos*]'] = 'Apple Development'
    settings['DEVELOPMENT_TEAM'] = selected_team if selected_team
  end
end
project.save
puts 'Embedded MoewKeyboard in PocketPal app target.'
