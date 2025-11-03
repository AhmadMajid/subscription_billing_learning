# -*- encoding: utf-8 -*-
# stub: committee 5.6.0 ruby lib

Gem::Specification.new do |s|
  s.name = "committee".freeze
  s.version = "5.6.0"

  s.required_rubygems_version = Gem::Requirement.new(">= 0".freeze) if s.respond_to? :required_rubygems_version=
  s.metadata = { "bug_tracker_uri" => "https://github.com/interagent/committee/issues", "changelog_uri" => "https://github.com/interagent/committee/blob/master/CHANGELOG.md", "rubygems_mfa_required" => "true", "source_code_uri" => "https://github.com/interagent/committee" } if s.respond_to? :metadata=
  s.require_paths = ["lib".freeze]
  s.authors = ["Brandur".freeze, "geemus (Wesley Beary)".freeze, "ota42y".freeze]
  s.date = "1980-01-02"
  s.email = ["brandur@mutelight.org".freeze, "geemus+github@gmail.com".freeze, "ota42y@gmail.com".freeze]
  s.executables = ["committee-stub".freeze]
  s.files = ["bin/committee-stub".freeze]
  s.homepage = "https://github.com/interagent/committee".freeze
  s.licenses = ["MIT".freeze]
  s.required_ruby_version = Gem::Requirement.new(">= 2.7.0".freeze)
  s.rubygems_version = "3.4.20".freeze
  s.summary = "A collection of Rack middleware to support JSON Schema.".freeze

  s.installed_by_version = "3.4.20" if s.respond_to? :installed_by_version

  s.specification_version = 4

  s.add_runtime_dependency(%q<json_schema>.freeze, ["~> 0.14", ">= 0.14.3"])
  s.add_runtime_dependency(%q<rack>.freeze, [">= 1.5"])
  s.add_runtime_dependency(%q<openapi_parser>.freeze, ["~> 2.0"])
  s.add_development_dependency(%q<minitest>.freeze, ["~> 5.3"])
  s.add_development_dependency(%q<rack-test>.freeze, [">= 0"])
  s.add_development_dependency(%q<rake>.freeze, ["~> 13.1"])
  s.add_development_dependency(%q<debug>.freeze, [">= 0"])
  s.add_development_dependency(%q<rubocop>.freeze, [">= 0"])
  s.add_development_dependency(%q<rubocop-performance>.freeze, [">= 0"])
  s.add_development_dependency(%q<simplecov>.freeze, [">= 0"])
end
