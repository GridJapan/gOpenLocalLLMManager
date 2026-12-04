// ローカルLLM管理ウィンドウ L2 の画面。管理サーバー（manager.py）に 1 秒ごとに状態を聞いて描く。
(() => {
  const token = document.querySelector('meta[name="l2-token"]').content;
  const $ = (id) => document.getElementById(id);
  const native = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.l2;   // 専用ウィンドウの中だけにある
  const STATE = { stopped: "止まっています", loading: "モデルを読み込んでいます…", loaded: "読み込み済み（すぐ答えます）", sleeping: "寝ています（依頼が来ると約 2 秒で起きます）" };
  const history = [];
  const MAX = 120;
  let last = null;
  let busy = false;
  let misses = 0;

  async function api(path, body) {
    const options = { headers: { "X-L2-Token": token } };
    if (body !== undefined) {
      options.method = "POST";
      options.headers["Content-Type"] = "application/json";
      options.body = JSON.stringify(body);
    }
    const response = await fetch(path, options);
    return response.json();
  }

  function message(text, error) {
    $("message").textContent = text;
    $("message").classList.toggle("error", Boolean(error));
  }

  function gib(bytes) { return (bytes / 1073741824).toFixed(1) + "GiB"; }

  function renderSetup(setup, dir) {
    const list = $("setup-list");
    list.textContent = "";
    const add = (text, command) => {
      const li = document.createElement("li");
      li.append(text + " ");
      const code = document.createElement("code");
      code.textContent = command;
      li.append(code);
      list.append(li);
    };
    if (!setup.llamaServer) add("llama-server（モデルを動かすプログラム）がありません。L2 フォルダのターミナルで実行:", "zsh setup.command");
    const missing = setup.files.filter((f) => !f.sizeOk);
    if (missing.length) {
      const detail = missing.map((f) => `${f.name}（${f.present ? gib(f.actualBytes) + " / " : ""}${gib(f.expectedBytes)}）`).join("、");
      add(`モデルのファイルが足りません: ${detail}。置き場所は ${setup.modelDir}。${dir} フォルダのターミナルで実行:`, "zsh download-model.command");
    }
    $("setup-card").hidden = setup.ready;
  }

  // 動かすモデルを選ぶ欄。動いている間に選び直すと、止めてから選んだほうを起動する（同時に 2 つは動かさない）
  function renderModels(data) {
    const list = $("model-list");
    const key = JSON.stringify([data.models, busy]);
    if (list.dataset.key === key) return;
    list.dataset.key = key;
    list.textContent = "";
    data.models.forEach((model) => {
      const row = document.createElement("button");
      row.type = "button";
      row.className = "model-row" + (model.selected ? " selected" : "");
      row.setAttribute("role", "radio");
      row.setAttribute("aria-checked", String(model.selected));
      row.disabled = busy;
      const dot = document.createElement("span"); dot.className = "dot";
      const name = document.createElement("span"); name.className = "name"; name.textContent = model.name;
      row.append(dot, name);
      if (model.badge) { const badge = document.createElement("span"); badge.className = "badge"; badge.textContent = model.badge; row.append(badge); }
      if (!model.ready) { const note = document.createElement("span"); note.className = "note"; note.textContent = "まだ入っていません"; row.append(note); }
      row.onclick = () => { if (!model.selected) act("/api/select", { id: model.id }); };
      list.append(row);
    });
  }

  function render(data) {
    last = data;
    const state = data.lastError && data.state === "stopped" ? "error" : data.state;
    $("model-title").textContent = data.model;
    $("model-badge").textContent = data.badge || "";
    $("model-badge").hidden = !data.badge;
    $("mark").className = "mark " + state;
    $("state-text").textContent = data.busy ? "答えています…" : (STATE[data.state] || data.state);
    $("cpu").textContent = data.state === "stopped" ? "--%" : Math.round(data.cpu || 0) + "%";
    $("memory").textContent = data.state === "stopped" ? "-- GB" : (data.memoryGB || 0).toFixed(1) + " GB";
    $("tokens").textContent = `${Math.round(data.tokInPerSec || 0)} / ${Math.round(data.tokOutPerSec || 0)}`;
    renderSetup(data.setup, data.dir);
    renderModels(data);
    const running = data.state !== "stopped";
    $("start").disabled = busy || running || !data.setup.ready;
    $("stop").disabled = busy || !running;
    $("restart").disabled = busy || !running;
    $("base-url").value = `http://127.0.0.1:${data.settings.apiPort}/v1`;
    $("model-id").value = data.modelId;
    if (data.lastError && data.state === "stopped") message(data.lastError, true);
    history.push({ cpu: data.cpu || 0, ram: data.memoryGB || 0, tin: data.tokInPerSec || 0, tout: data.tokOutPerSec || 0 });
    if (history.length > MAX) history.shift();
    draw(data.totalMemoryGB || 64);
  }

  function draw(totalGB) {
    const canvas = $("graph");
    const ratio = window.devicePixelRatio || 1;
    const width = canvas.clientWidth, height = canvas.clientHeight;
    if (canvas.width !== width * ratio) { canvas.width = width * ratio; canvas.height = height * ratio; }
    const g = canvas.getContext("2d");
    g.setTransform(ratio, 0, 0, ratio, 0, 0);
    g.clearRect(0, 0, width, height);
    g.strokeStyle = "#eef2f7"; g.lineWidth = 1;
    for (let i = 1; i < 4; i++) { const y = (height * i) / 4; g.beginPath(); g.moveTo(0, y); g.lineTo(width, y); g.stroke(); }
    const line = (key, color, scale) => {
      g.strokeStyle = color; g.lineWidth = 1.6; g.beginPath();
      history.forEach((sample, i) => {
        const x = width - (history.length - 1 - i) * (width / (MAX - 1));
        const y = height - 3 - Math.min(1, sample[key] / scale) * (height - 8);
        if (i) g.lineTo(x, y); else g.moveTo(x, y);
      });
      g.stroke();
    };
    const top = (key, floor) => Math.max(floor, ...history.map((s) => s[key]));
    line("ram", "#16a34a", totalGB);
    line("cpu", "#2563eb", top("cpu", 100));
    line("tin", "#ca8a04", top("tin", 500));
    line("tout", "#db2777", top("tout", 80));
  }

  async function poll() {
    try {
      render(await api("/api/status"));
      misses = 0;
    } catch (_error) {
      $("mark").className = "mark error";
      $("state-text").textContent = "管理サーバーにつながりません";
      // 管理サーバーが終わったら（l2ctl.command quit など）、専用の窓も閉じる
      if (native && ++misses >= 3) native.postMessage({ action: "quit" });
    }
  }

  async function act(path, body) {
    busy = true;
    if (last) render(last);
    try {
      const result = await api(path, body === undefined ? {} : body);
      message(result.message, !result.ok);
      return result;
    } catch (_error) {
      message("管理サーバーにつながりません", true);
      return { ok: false };
    } finally {
      busy = false;
      poll();
    }
  }

  async function copyText(text) {
    if (native) { native.postMessage({ action: "copy", text }); return true; }
    try { await navigator.clipboard.writeText(text); return true; } catch (_error) { return false; }
  }

  $("start").onclick = () => act("/api/start");
  $("stop").onclick = () => act("/api/stop");
  $("restart").onclick = () => act("/api/restart");
  $("quit").onclick = async () => {
    await act("/api/quit");
    $("state-text").textContent = "終了しました。このウィンドウを閉じてください";
    if (native) native.postMessage({ action: "quit" });
  };
  $("copy").onclick = async () => {
    const info = await api("/api/connection");
    $("lan-row").hidden = !info.lanBaseUrl;
    $("lan-url").value = info.lanBaseUrl;
    const lines = [`API 接続先（この Mac の中から）: ${info.baseUrl}`, `モデル名: ${info.model}`, "形式: OpenAI 互換（/v1/chat/completions）"];
    if (info.allowLan) lines.push(`API 接続先（同じネットワークの別の PC から）: ${info.lanBaseUrl}`, `API キー（Authorization: Bearer）: ${info.apiKey}`);
    else lines.push("API キー: 不要（この Mac の中からだけ使える）");
    $("copy-status").textContent = (await copyText(lines.join("\n"))) ? "コピーしました" : "コピーできませんでした";
    setTimeout(() => { $("copy-status").textContent = ""; }, 2500);
  };
  $("open-settings").onclick = () => {
    if (!last) return;
    const select = $("context");
    select.textContent = "";
    last.contexts.forEach((value) => {
      const option = document.createElement("option");
      option.value = value;
      option.textContent = value >= 1048576 ? `${value.toLocaleString()}（1M・メモリ 約 38GB）` : `${value.toLocaleString()}（${Math.round(value / 1024)}K）`;
      select.append(option);
    });
    select.value = last.settings.context;
    $("idle").value = last.settings.idleMinutes;
    $("port").value = last.settings.apiPort;
    $("lan").checked = last.settings.allowLan;
    $("settings").hidden = false;
  };
  $("cancel").onclick = () => { $("settings").hidden = true; };
  $("apply").onclick = async () => {
    const result = await act("/api/settings", {
      context: Number($("context").value), idleMinutes: Number($("idle").value), apiPort: Number($("port").value), allowLan: $("lan").checked,
    });
    if (result.ok) $("settings").hidden = true;
  };
  if (native) {
    $("top-toggle").hidden = false;
    $("always-on-top").onchange = (event) => native.postMessage({ action: "top", value: event.target.checked });
  }
  window.addEventListener("resize", () => last && draw(last.totalMemoryGB || 64));
  poll();
  setInterval(poll, 1000);
})();
