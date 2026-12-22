// 实现责任人：钟启隽
document.querySelector("#login").onsubmit = async event => {
  event.preventDefault();
  try {
    await api("/auth/login", {method: "POST", body: Object.fromEntries(new FormData(event.target))});
    location.assign("/");
  } catch (error) { document.querySelector("[role=alert]").textContent = error.message; }
};
