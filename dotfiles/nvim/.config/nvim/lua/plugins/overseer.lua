require("overseer").setup({
  -- runners not installed here; make, cargo and CMake presets stay
  disable_template_modules = {
    "overseer.template.cargo-make",
    "overseer.template.composer",
    "overseer.template.deno",
    "overseer.template.just",
    "overseer.template.mage",
    "overseer.template.mise",
    "overseer.template.mix",
    "overseer.template.npm",
    "overseer.template.rake",
    "overseer.template.task",
    "overseer.template.tox",
    "overseer.template.vscode",
  },
})
