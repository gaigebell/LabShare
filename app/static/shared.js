// 实现责任人：钟启隽
async function api(path, options = {}) {
  const config = {...options, headers: {"Content-Type": "application/json"}};
  if (options.body !== undefined) config.body = JSON.stringify(options.body);
  const response = await fetch("/api/v1" + path, config);
  const payload = await response.json();
  if (!payload.ok) {
    if (response.status === 401 && location.pathname !== "/auth") location.assign("/auth");
    throw new Error(payload.error.message);
  }
  return payload.data;
}
function showError(error) {
  const dialog = document.querySelector("#failure");
  dialog.querySelector("p").textContent = error.message;
  dialog.showModal();
}
document.addEventListener("DOMContentLoaded", () => {
  const logout = document.querySelector("#logout");
  if (logout) logout.onclick = async () => {
    try { await api("/auth/logout", {method: "POST"}); }
    finally { location.assign("/auth"); }
  };
});
