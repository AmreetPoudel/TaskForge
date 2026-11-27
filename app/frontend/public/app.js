// Same-origin relative URLs: works behind nginx locally and behind the ALB.
const rows = document.getElementById("rows");
const err = document.getElementById("err");

const esc = (s) => String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));

async function api(path, opts = {}) {
  const res = await fetch(`/api${path}`, { headers: { "Content-Type": "application/json" }, ...opts });
  if (!res.ok) throw new Error(`${res.status} ${await res.text()}`);
  return res.status === 204 ? null : res.json();
}

async function refresh() {
  try {
    const tasks = await api("/tasks");
    rows.innerHTML = tasks.map((t) => `
      <tr>
        <td>${t.id}</td>
        <td>${esc(t.title)}<br><span class="hint">${esc(t.description)}</span></td>
        <td><span class="s ${esc(t.status)}">${esc(t.status)}</span></td>
        <td>${t.attempts}</td>
        <td><code>${esc(t.result ? JSON.stringify(t.result) : t.last_error)}</code></td>
        <td><button onclick="del(${t.id})">Delete</button></td>
      </tr>`).join("");
    err.textContent = "";
  } catch (e) {
    err.textContent = e.message;
  }
}

async function del(id) {
  await api(`/tasks/${id}`, { method: "DELETE" }).catch((e) => (err.textContent = e.message));
  refresh();
}

document.getElementById("f").addEventListener("submit", async (e) => {
  e.preventDefault();
  const data = Object.fromEntries(new FormData(e.target));
  try {
    await api("/tasks", { method: "POST", body: JSON.stringify(data) });
    e.target.reset();
  } catch (e2) {
    err.textContent = e2.message;
  }
  refresh();
});

// Load test: fire N "create task" requests at the same time.
document.getElementById("burstBtn").addEventListener("click", async () => {
  const n = Math.min(1000, Math.max(1, Number(document.getElementById("burstCount").value) || 1));
  const out = document.getElementById("burstResult");
  out.textContent = `sending ${n}...`;
  const start = performance.now();
  const results = await Promise.allSettled(
    Array.from({ length: n }, (_, i) =>
      api("/tasks", { method: "POST", body: JSON.stringify({ title: `load test ${i + 1}` }) })),
  );
  const ok = results.filter((r) => r.status === "fulfilled").length;
  const secs = ((performance.now() - start) / 1000).toFixed(2);
  out.textContent = `${ok} ok, ${n - ok} failed in ${secs}s`;
  refresh();
});

refresh();
setInterval(refresh, 2000);
