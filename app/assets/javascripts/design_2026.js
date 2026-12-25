// Buttons that copy the address in data-copy and confirm it with the text in data-copied
document.addEventListener("click", async (event) => {
  const button = event.target.closest("[data-copy]");
  if (!button) { return; }

  const { copy, copied } = button.dataset;
  try {
    await navigator.clipboard.writeText(copy);
    button.textContent = copied;
  } catch {
    // Not allowed or not supported: show the address, so that it can be copied by hand
    window.prompt(button.textContent, copy);
  }
});
