# Local LLM host profile (Mac-Minicore only).
#
# The GPU (Metal) stays on macOS; the try-omarchy VM has no Vulkan. Servers
# bind to the Tailscale address, so Omarchy-Mini reaches them over the tailnet.
# Metal working-set budget is about 24 GiB, shared with the try-omarchy VM
# (6 GiB guest). FIM and copilot-api are off (2027-01-02) to free RAM for the
# VM: Neovim uses copilot.vim directly, and copilot-api had no real clients.
# Check the memory notes in ~/.llama.cpp/scripts/start-llama-*.sh before
# re-enabling FIM or enlarging the chat context.
{
  imports = [
    ../../modules/darwin/llama-qwen-server.nix
    ../../modules/darwin/llama-embed-server.nix
    ../../modules/darwin/llama-fim-server.nix
    ../../modules/darwin/copilot-api.nix
  ];

  custom.services = {
    # Loopback GitHub Copilot proxy on :4141. Off: nothing on this host called it.
    copilotApi.enable = false;

    # Qwen router on :8081 (default Qwen4-35B-A3B-256K)
    llamaQwen = {
      enable = true;
      scriptPath = "/Users/jeridf/.llama.cpp/scripts/start-llama-qwen.sh";
    };

    # Dedicated embeddings endpoint on :8082
    llamaEmbed = {
      enable = true;
      scriptPath = "/Users/jeridf/.llama.cpp/scripts/start-llama-embed.sh";
    };

    # Fill-in-the-middle code completion endpoint on :8080 (llama.vim).
    # Off to save RAM; Neovim uses copilot.vim for inline completion.
    llamaFim = {
      enable = false;
      scriptPath = "/Users/jeridf/.llama.cpp/scripts/start-llama-fim.sh";
    };
  };

  homebrew.brews = [
    "llama.cpp" # LLaMA model inference
    "hf" # huggingface cli
    "llmfit" # LLM system fit
    # Note: omlx installed via .dmg
  ];
}
