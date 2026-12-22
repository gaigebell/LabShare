// 实现责任人：唐林
"use strict";

queueView("/experiments", (item, panel, button, update) => {
  const url = "/experiments/" + item.id;
  if (item.status === "ASSIGNED") {
    panel.append(button("开始实验", async () => {
      await api(url + "/start", {method: "POST", body: {}});
      await update("#" + item.id + " 已开始", 1);
    }));
  } else if (item.status === "RUNNING") {
    const samples = document.createElement("input");
    samples.type = "number";
    samples.min = "1";
    samples.required = true;
    samples.placeholder = "实际样品数";
    samples.setAttribute("aria-label", "实际样品数");
    panel.append(samples, button("完成实验", async () => {
      if (!samples.reportValidity()) return;
      const body = {actual_samples: samples.value};
      const data = await api(url + "/complete", {method: "POST", body});
      await update("#" + item.id + " 已完成，实际用时 " + data.actual_seconds + " 秒。", 1);
    }));
  }
});
