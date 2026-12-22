// 实现责任人：钟启隽
api("/auth/profile").then(({items}) => {
  const profile = document.querySelector("#profile");
  for (const row of items) {
    const p = document.createElement("p");
    p.textContent = [row.staff_no, row.name, row.contact, row.category || "尚未持证",
      row.grade, row.valid_until && new Date(row.valid_until).toISOString().slice(0, 10) + " 到期"].filter(Boolean).join(" · ");
    profile.append(p);
  }
}).catch(showError);
