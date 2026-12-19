CI.run do
  step "Setup", "ruby bin/setup --skip-server"
  step "Assets", "ruby bin/rails tailwindcss:build"
  step "Tests", "ruby bin/rails test"
end
