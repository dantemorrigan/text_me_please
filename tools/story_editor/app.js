(() => {
  const state = {
    nights: [],
    characters: [],
    addresses: [],
    godotAvailable: false,
    activeShift: 1,
    activeTab: "cases",
    selectedCaseIdx: 0,
    selectedCharIdx: 0,
    charFilter: "",
    dirty: false,
  };

  const $ = (sel) => document.querySelector(sel);
  const esc = (s) =>
    String(s ?? "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");

  function fmtTime(min) {
    const m = Math.max(0, Math.min(360, Number(min) || 0));
    const h = m < 60 ? 12 : Math.floor(m / 60);
    const mm = String(m % 60).padStart(2, "0");
    return `${h}:${mm} AM`;
  }

  function currentNight() {
    return state.nights.find((n) => n.shift === state.activeShift) || state.nights[0];
  }

  function markDirty(flag = true) {
    state.dirty = flag;
    $("#dirtyDot").classList.toggle("show", flag);
  }

  function toast(msg, isError = false) {
    const host = $("#toastHost");
    const el = document.createElement("div");
    el.className = "toast" + (isError ? " error" : "");
    el.textContent = msg;
    host.appendChild(el);
    setTimeout(() => el.remove(), 3200);
  }

  async function api(url, opts = {}) {
    const res = await fetch(url, {
      headers: { "Content-Type": "application/json" },
      ...opts,
    });
    return res.json();
  }

  async function loadState(keepShift = null) {
    const data = await api("/api/state");
    state.nights = data.nights || [];
    state.characters = data.characters || [];
    state.addresses = data.addresses || [];
    state.godotAvailable = !!data.godot_available;
    if (keepShift && state.nights.some((n) => n.shift === keepShift)) {
      state.activeShift = keepShift;
    } else if (!state.nights.some((n) => n.shift === state.activeShift) && state.nights.length) {
      state.activeShift = state.nights[0].shift;
    }
    state.selectedCaseIdx = 0;
    state.selectedCharIdx = 0;
    markDirty(false);
    renderAll();
  }

  function renderAddressList() {
    const dl = $("#addressList");
    dl.innerHTML = state.addresses
      .map((a) => `<option value="${esc(a.address)}">${esc(a.street || a.address)}</option>`)
      .join("");
  }

  function renderNightStrip() {
    const strip = $("#nightStrip");
    strip.innerHTML = state.nights
      .map((n) => {
        const active = n.shift === state.activeShift ? "active" : "";
        let tag = "";
        if (!n.builtin) tag = `<span class="pill-tag custom">своя</span>`;
        else if (n.override) tag = `<span class="pill-tag">изм.</span>`;
        return `<button class="night-pill ${active}" data-shift="${n.shift}">Ночь ${n.shift}${tag}</button>`;
      })
      .join("");
    strip.querySelectorAll(".night-pill").forEach((btn) => {
      btn.addEventListener("click", () => {
        const next = Number(btn.dataset.shift);
        if (next === state.activeShift) return;
        if (state.dirty && !confirm("Есть несохранённые изменения. Переключить ночь без сохранения?")) return;
        state.activeShift = next;
        state.selectedCaseIdx = 0;
        markDirty(false);
        renderAll();
      });
    });
  }

  function renderNightHeader() {
    const n = currentNight();
    if (!n) return;
    $("#nightTitle").value = n.title || `Ночь ${n.shift}`;
    const badge = $("#nightBadge");
    const resetBtn = $("#btnResetOrDelete");
    if (!n.builtin) {
      badge.className = "badge custom";
      badge.textContent = "Своя ночь · JSON";
      resetBtn.textContent = "Удалить ночь";
      resetBtn.disabled = false;
    } else if (n.override) {
      badge.className = "badge override";
      badge.textContent = "Встроенная · изменена";
      resetBtn.textContent = "Сбросить к оригиналу";
      resetBtn.disabled = false;
    } else {
      badge.className = "badge";
      badge.textContent = "Встроенная · оригинал";
      resetBtn.textContent = "Сбросить к оригиналу";
      resetBtn.disabled = true;
    }
    $("#btnLaunch").disabled = !state.godotAvailable;
    $("#cntCases").textContent = String((n.cases || []).length);
    $("#cntChars").textContent = String(state.characters.length);
  }

  function renderTimeline() {
    const n = currentNight();
    if (!n) return;
    const host = $("#timelineItems");
    const items = [];
    (n.cases || []).forEach((c, idx) => {
      const cls = c.priority === "urgent" ? "urgent" : c.phone ? "phone" : "chat";
      items.push({
        minute: Number(c.minute) || 0,
        icon: c.phone ? "📞" : "💬",
        text: c.name || c.id || "Заявка",
        cls,
        title: `${fmtTime(c.minute)} — ${c.name} (${c.issue || "Заявка"})`,
        onClick: () => {
          state.selectedCaseIdx = idx;
          switchTab("cases");
          renderCases();
        },
      });
    });
    const ev = n.events || {};
    if (ev.outage?.enabled) {
      items.push({ minute: ev.outage.minute, icon: "⚡", text: "Свет", cls: "threat", title: `${fmtTime(ev.outage.minute)} — Отключение питания`, onClick: () => switchTab("events") });
    }
    (ev.false_couriers || []).forEach((m, i) => {
      items.push({ minute: m, icon: "📦", text: `Курьер ${i + 1}`, cls: "threat", title: `${fmtTime(m)} — Ложный курьер`, onClick: () => switchTab("events") });
    });
    if (ev.silhouette_knock?.enabled) {
      items.push({ minute: ev.silhouette_knock.minute, icon: "👤", text: "Стук", cls: "threat", title: `${fmtTime(ev.silhouette_knock.minute)} — Стук в дверь`, onClick: () => switchTab("events") });
    }
    if (ev.basement_sleeper?.enabled) {
      items.push({ minute: ev.basement_sleeper.minute, icon: "🏚", text: "Подвал", cls: "threat", title: `${fmtTime(ev.basement_sleeper.minute)} — Бездомный на Камере 03`, onClick: () => switchTab("events") });
    }
    if (ev.stalker?.enabled) {
      items.push({ minute: ev.stalker.minute, icon: "👁", text: "Сталкер", cls: "threat", title: `${fmtTime(ev.stalker.minute)} — Сталкер на лестнице`, onClick: () => switchTab("events") });
    }
    (n.personal_messages || []).forEach((p) => {
      items.push({ minute: p.minute, icon: "✉", text: p.sender || "Личное", cls: "personal", title: `${fmtTime(p.minute)} — ${p.sender}: ${p.text}`, onClick: () => switchTab("personal") });
    });

    const track = $("#timelineTrack");
    host.innerHTML = "";
    const groups = [
      items.filter((it) => it.cls === "chat" || it.cls === "phone" || it.cls === "urgent"),
      items.filter((it) => it.cls === "threat"),
      items.filter((it) => it.cls === "personal"),
    ].filter((g) => g.length > 0);

    const trackWidth = Math.max(320, track.clientWidth || 900);
    const rowStep = 28;
    const padTop = 6;
    const groupGap = 8;
    let cursorY = padTop;

    groups.forEach((group, gIdx) => {
      if (gIdx > 0) {
        const line = document.createElement("div");
        line.className = "timeline-lane-line";
        line.style.top = `${cursorY - Math.floor(groupGap / 2)}px`;
        host.appendChild(line);
      }
      group.sort((a, b) => a.minute - b.minute);
      const laneEnds = [];
      group.forEach((it) => {
        const pct = Math.max(0.5, Math.min(99.5, (it.minute / 360) * 100));
        const alignRight = pct > 82;
        const el = document.createElement("div");
        el.className = `tl-dot ${it.cls}${alignRight ? " align-right" : ""}`;
        el.style.left = `${pct}%`;
        el.style.top = `${cursorY}px`;
        el.innerHTML = `<span class="tl-icon">${it.icon}</span><span class="tl-text">${esc(it.text)}</span>`;
        el.title = it.title;
        el.addEventListener("click", it.onClick);
        host.appendChild(el);

        const w = Math.max(48, el.offsetWidth || 110);
        const x = (pct / 100) * trackWidth;
        const leftPx = alignRight ? x - w : x;
        const rightPx = leftPx + w + 6;
        let lane = 0;
        while (lane < laneEnds.length && laneEnds[lane] > leftPx) {
          lane++;
        }
        laneEnds[lane] = rightPx;
        el.style.top = `${cursorY + lane * rowStep}px`;
      });
      cursorY += Math.max(1, laneEnds.length) * rowStep + groupGap;
    });

    track.style.height = `${Math.max(68, cursorY)}px`;
  }

  function renderCases() {
    const n = currentNight();
    if (!n) return;
    const cases = n.cases || [];
    $("#cntCases").textContent = String(cases.length);
    const list = $("#caseList");
    if (!cases.length) {
      list.innerHTML = `<div class="empty-state">Заявок пока нет. Нажми «+ Заявка».</div>`;
      $("#caseEditor").innerHTML = `<div class="empty-state">Выбери или создай заявку слева.</div>`;
      return;
    }
    if (state.selectedCaseIdx >= cases.length) state.selectedCaseIdx = cases.length - 1;
    list.innerHTML = cases
      .map((c, idx) => {
        const active = idx === state.selectedCaseIdx ? "active" : "";
        const tags = [
          `<span class="mini-tag ${c.phone ? "phone" : ""}">${c.phone ? "📞 Звонок" : "💬 Чат"}</span>`,
          c.priority === "urgent" ? `<span class="mini-tag urgent">Срочная</span>` : "",
          c.priority === "routine" ? `<span class="mini-tag">На утро</span>` : "",
          c.police ? `<span class="mini-tag police">Полиция</span>` : "",
        ].join("");
        return `
          <button class="list-item ${active}" data-idx="${idx}">
            <div class="list-item-top">
              <span class="list-item-name">${esc(c.name || c.id || "Без имени")}</span>
              <span class="list-item-time">${fmtTime(c.minute)}</span>
            </div>
            <div class="list-item-sub">${esc(c.issue || c.text || "—")}</div>
            <div class="list-item-tags">${tags}</div>
          </button>`;
      })
      .join("");
    list.querySelectorAll(".list-item").forEach((btn) => {
      btn.addEventListener("click", () => {
        state.selectedCaseIdx = Number(btn.dataset.idx);
        renderCases();
      });
    });

    const c = cases[state.selectedCaseIdx];
    const ed = $("#caseEditor");
    const needsCrew = !c.no_crew && !!c.crew;
    const rawDeadline = (Number(c.minute) || 0) + (Number(c.window) || 0);
    const effectiveDeadline = needsCrew ? Math.min(324, rawDeadline) : Math.min(360, rawDeadline);
    const deadlineHint =
      c.priority === "urgent" && c.window > 0
        ? `<div class="${effectiveDeadline - c.minute < 30 ? "hint-warn" : "hint-ok"}">Дедлайн в игре: до ${fmtTime(effectiveDeadline)} (${Math.max(0, effectiveDeadline - c.minute)} мин на реакцию)</div>`
        : "";

    const charOptions = state.characters
      .map((ch, i) => `<option value="${i}">${esc(ch.name)} (${esc(ch.street || ch.address || "без адреса")})</option>`)
      .join("");

    ed.innerHTML = `
      <div class="form-section">
        <div class="section-title">
          <span>Основные параметры заявки</span>
          <div style="display:flex;gap:6px;">
            <button class="btn btn-sm btn-ghost" id="btnDupCase">Дублировать</button>
            <button class="btn btn-sm btn-danger" id="btnDelCase">Удалить</button>
          </div>
        </div>
        <div class="form-grid cols-2" style="margin-bottom:12px">
          <div class="field">
            <label>Подставить персонажа из базы</label>
            <select id="pickChar">
              <option value="">— Выбрать персонажа —</option>
              ${charOptions}
            </select>
          </div>
          <div class="field">
            <label>ID заявки (уникальный)</label>
            <input type="text" data-k="id" value="${esc(c.id)}" />
          </div>
        </div>
        <div class="form-grid">
          <div class="field full">
            <label>Время поступления (минуты смены: 0..350)</label>
            <div class="time-row">
              <input type="range" min="0" max="350" step="1" data-k="minute" data-type="int" value="${Number(c.minute) || 0}" />
              <span class="time-pill" id="caseTimePill">${fmtTime(c.minute)}</span>
            </div>
          </div>
          <div class="field">
            <label>Имя жильца</label>
            <input type="text" data-k="name" value="${esc(c.name)}" />
          </div>
          <div class="field">
            <label>Аватар</label>
            <select data-k="avatar">
              <option value="masculine" ${c.avatar === "masculine" ? "selected" : ""}>Мужской</option>
              <option value="feminine" ${c.avatar === "feminine" ? "selected" : ""}>Женский</option>
              <option value="neutral" ${c.avatar === "neutral" ? "selected" : ""}>Нейтральный</option>
            </select>
          </div>
          <div class="field">
            <label>Канал связи</label>
            <select data-k="phone" data-type="bool">
              <option value="false" ${!c.phone ? "selected" : ""}>💬 Чат (сообщение)</option>
              <option value="true" ${c.phone ? "selected" : ""}>📞 Телефонный звонок</option>
            </select>
          </div>
          <div class="field">
            <label>Голос (для звонка)</label>
            <select data-k="voice">
              <option value="male" ${c.voice !== "female" ? "selected" : ""}>Мужской</option>
              <option value="female" ${c.voice === "female" ? "selected" : ""}>Женский</option>
            </select>
          </div>
        </div>
      </div>

      <div class="form-section">
        <div class="section-title"><span>Адрес и маршрутизация</span></div>
        <div class="form-grid">
          <div class="field">
            <label>ID адреса (напр. maple-14)</label>
            <input type="text" list="addressList" data-k="address" value="${esc(c.address)}" />
          </div>
          <div class="field">
            <label>Улица и дом</label>
            <input type="text" data-k="street" value="${esc(c.street)}" />
          </div>
          <div class="field">
            <label>Квартира / место</label>
            <input type="text" data-k="unit" value="${esc(c.unit)}" />
          </div>
          <div class="field">
            <label>Краткая суть (заметка)</label>
            <input type="text" data-k="issue" value="${esc(c.issue)}" />
          </div>
          <div class="field">
            <label>Нужная бригада</label>
            <select data-k="crew">
              <option value="" ${!c.crew ? "selected" : ""}>Не требуется</option>
              <option value="Electric 01" ${c.crew === "Electric 01" ? "selected" : ""}>⚡ Электрики 01</option>
              <option value="Plumbing 01" ${c.crew === "Plumbing 01" ? "selected" : ""}>🔧 Сантехники 01</option>
              <option value="any" ${c.crew === "any" ? "selected" : ""}>Любая бригада</option>
            </select>
          </div>
          <div class="field">
            <label>Приоритет</label>
            <select data-k="priority">
              <option value="normal" ${!c.priority || c.priority === "normal" || c.priority === "shift" ? "selected" : ""}>Обычная (до конца смены)</option>
              <option value="urgent" ${c.priority === "urgent" ? "selected" : ""}>🔥 Срочная (с дедлайном)</option>
              <option value="routine" ${c.priority === "routine" ? "selected" : ""}>На утро (можно перенести)</option>
            </select>
          </div>
          <div class="field">
            <label>Окно срочности (мин, 0 = нет)</label>
            <input type="number" min="0" max="240" data-k="window" data-type="int" value="${Number(c.window) || 0}" />
            ${deadlineHint}
          </div>
          <div class="field full">
            <div class="check-row">
              <label class="check-label"><input type="checkbox" data-k="police" ${c.police ? "checked" : ""} /> Полиция актуальна / можно передать</label>
              <label class="check-label"><input type="checkbox" data-k="no_crew" ${c.no_crew ? "checked" : ""} /> Без выезда бригады (только полиция)</label>
            </div>
          </div>
        </div>
      </div>

      <div class="form-section">
        <div class="section-title"><span>Тексты и исходы</span></div>
        <div class="form-grid">
          <div class="field full">
            <label>Первая реплика жильца</label>
            <textarea data-k="text">${esc(c.text)}</textarea>
          </div>
          <div class="field full">
            <label>Сообщение при успешном закрытии (done)</label>
            <textarea data-k="done" style="min-height:52px">${esc(c.done)}</textarea>
          </div>
          <div class="field full">
            <label>Сообщение при просрочке (expiry — для срочных заявок)</label>
            <textarea data-k="expiry" style="min-height:52px">${esc(c.expiry)}</textarea>
          </div>
        </div>
      </div>

      <div class="form-section">
        <div class="section-title">
          <span>Вопросы диспетчера и ответы (${(c.questions || []).length})</span>
          <button class="btn btn-sm btn-primary" id="btnAddQ">+ Вопрос</button>
        </div>
        <div id="questionsHost"></div>
      </div>
    `;

    // Bind field updates
    ed.querySelectorAll("[data-k]").forEach((el) => {
      const handler = () => {
        const key = el.dataset.k;
        let val;
        if (el.type === "checkbox") val = el.checked;
        else if (el.dataset.type === "int") val = parseInt(el.value, 10) || 0;
        else if (el.dataset.type === "bool") val = el.value === "true";
        else val = el.value;
        c[key] = val;
        if (key === "address") {
          const match = state.addresses.find((a) => a.address === val);
          if (match && !c.street) c.street = match.street;
        }
        if (key === "minute") {
          $("#caseTimePill").textContent = fmtTime(val);
        }
        markDirty(true);
        renderTimeline();
        if (["name", "minute", "issue", "phone", "priority", "police", "no_crew", "crew", "window"].includes(key)) {
          renderCasesListOnly();
        }
      };
      el.addEventListener("input", handler);
      el.addEventListener("change", handler);
    });

    $("#pickChar").addEventListener("change", (e) => {
      const idx = e.target.value;
      if (idx === "") return;
      const ch = state.characters[Number(idx)];
      if (!ch) return;
      c.name = ch.name;
      c.avatar = ch.avatar || "masculine";
      c.voice = ch.voice || "male";
      if (ch.address) c.address = ch.address;
      if (ch.street) c.street = ch.street;
      if (ch.unit) c.unit = ch.unit;
      markDirty(true);
      renderCases();
      renderTimeline();
    });

    $("#btnDupCase").addEventListener("click", () => {
      const copy = JSON.parse(JSON.stringify(c));
      copy.id = `${c.id}-copy`;
      copy.minute = Math.min(340, (Number(c.minute) || 0) + 15);
      n.cases.push(copy);
      n.cases.sort((a, b) => a.minute - b.minute);
      state.selectedCaseIdx = n.cases.indexOf(copy);
      markDirty(true);
      renderCases();
      renderTimeline();
    });

    $("#btnDelCase").addEventListener("click", () => {
      if (!confirm(`Удалить заявку «${c.name || c.id}»?`)) return;
      n.cases.splice(state.selectedCaseIdx, 1);
      state.selectedCaseIdx = Math.max(0, state.selectedCaseIdx - 1);
      markDirty(true);
      renderCases();
      renderTimeline();
    });

    $("#btnAddQ").addEventListener("click", () => {
      c.questions = c.questions || [];
      c.questions.push({ prompt: "", answer: "", forward_label: "", forward_text: "", reveals_specialty: false });
      markDirty(true);
      renderQuestions(c);
    });

    renderQuestions(c);
  }

  function renderCasesListOnly() {
    const n = currentNight();
    if (!n) return;
    const cases = n.cases || [];
    const list = $("#caseList");
    list.querySelectorAll(".list-item").forEach((btn, idx) => {
      const c = cases[idx];
      if (!c) return;
      btn.querySelector(".list-item-name").textContent = c.name || c.id || "Без имени";
      btn.querySelector(".list-item-time").textContent = fmtTime(c.minute);
      btn.querySelector(".list-item-sub").textContent = c.issue || c.text || "—";
    });
  }

  function renderQuestions(c) {
    const host = $("#questionsHost");
    const qs = c.questions || [];
    if (!qs.length) {
      host.innerHTML = `<div class="empty-state" style="padding:14px">Вопросов пока нет. Нажми «+ Вопрос», чтобы добавить диалог.</div>`;
      return;
    }
    host.innerHTML = qs
      .map(
        (q, i) => `
      <div class="sub-card" data-qi="${i}">
        <div class="sub-card-head">
          <span>Вопрос #${i + 1}</span>
          <button class="btn btn-sm btn-danger" data-del-q="${i}">Удалить</button>
        </div>
        <div class="form-grid">
          <div class="field full">
            <label>Вопрос диспетчера</label>
            <input type="text" data-qk="prompt" value="${esc(q.prompt)}" placeholder="Что спросить у жильца?" />
          </div>
          <div class="field full">
            <label>Ответ жильца</label>
            <textarea data-qk="answer" style="min-height:48px" placeholder="Ответ…">${esc(q.answer)}</textarea>
          </div>
          <div class="field">
            <label>Кнопка передачи бригаде (необязательно)</label>
            <input type="text" data-qk="forward_label" value="${esc(q.forward_label)}" placeholder="Передать детали" />
          </div>
          <div class="field">
            <label>Текст для бригады (необязательно)</label>
            <input type="text" data-qk="forward_text" value="${esc(q.forward_text)}" placeholder="Краткая сводка бригаде" />
          </div>
          <div class="field full">
            <label class="check-label"><input type="checkbox" data-qk="reveals_specialty" ${q.reveals_specialty ? "checked" : ""} /> Ответ раскрывает нужную специализацию бригады</label>
          </div>
        </div>
      </div>`
      )
      .join("");

    host.querySelectorAll(".sub-card").forEach((card) => {
      const qi = Number(card.dataset.qi);
      card.querySelectorAll("[data-qk]").forEach((el) => {
        const fn = () => {
          qs[qi][el.dataset.qk] = el.type === "checkbox" ? el.checked : el.value;
          markDirty(true);
        };
        el.addEventListener("input", fn);
        el.addEventListener("change", fn);
      });
      card.querySelector("[data-del-q]").addEventListener("click", () => {
        qs.splice(qi, 1);
        markDirty(true);
        renderQuestions(c);
      });
    });
  }

  function renderEvents() {
    const n = currentNight();
    if (!n) return;
    n.events = n.events || {};
    const ev = n.events;
    ev.outage = ev.outage || { enabled: false, minute: 194 };
    ev.false_couriers = ev.false_couriers || [];
    ev.silhouette_knock = ev.silhouette_knock || { enabled: false, minute: 272 };
    ev.basement_sleeper = ev.basement_sleeper || { enabled: false, minute: 178, duration: 34 };
    ev.stalker = ev.stalker || { enabled: false, minute: 292, stairs_minutes: 10 };
    ev.camera_faults = ev.camera_faults || [];
    ev.debrief = ev.debrief || { enabled: false, minute: 326 };

    const host = $("#eventsEditor");
    host.innerHTML = `
      <div class="event-card">
        <div class="event-card-head">
          <div class="event-card-title">⚡ Отключение питания</div>
          <label class="check-label"><input type="checkbox" id="evOutageOn" ${ev.outage.enabled ? "checked" : ""} /> Вкл</label>
        </div>
        <p class="event-desc">Плановый сбой генератора. Игроку придётся спуститься в подвал и перезапустить стартер.</p>
        <div class="time-row">
          <input type="range" min="20" max="330" id="evOutageMin" value="${ev.outage.minute}" />
          <span class="time-pill" id="evOutagePill">${fmtTime(ev.outage.minute)}</span>
        </div>
      </div>

      <div class="event-card">
        <div class="event-card-head">
          <div class="event-card-title">📦 Ложные курьеры</div>
          <button class="btn btn-sm btn-primary" id="btnAddCourier">+ Курьер</button>
        </div>
        <p class="event-desc">Приходят к наружной двери (Камера 01). Если дверь не заперта — пробираются в коридор.</p>
        <div id="couriersList" class="stack"></div>
      </div>

      <div class="event-card">
        <div class="event-card-head">
          <div class="event-card-title">🏚 Бездомный в подвале (Камера 03)</div>
          <label class="check-label"><input type="checkbox" id="evBaseOn" ${ev.basement_sleeper.enabled ? "checked" : ""} /> Вкл</label>
        </div>
        <p class="event-desc">Появляется на Камере 03. Если не вызвать патруль вовремя — вырубит генератор.</p>
        <div class="field" style="margin-bottom:8px">
          <label>Время появления</label>
          <div class="time-row">
            <input type="range" min="30" max="320" id="evBaseMin" value="${ev.basement_sleeper.minute}" />
            <span class="time-pill" id="evBasePill">${fmtTime(ev.basement_sleeper.minute)}</span>
          </div>
        </div>
        <div class="field">
          <label>Сколько минут до отключения генератора</label>
          <input type="number" min="10" max="90" id="evBaseDur" value="${ev.basement_sleeper.duration}" />
        </div>
      </div>

      <div class="event-card">
        <div class="event-card-head">
          <div class="event-card-title">👁 Сталкер (Лестница → Дверь)</div>
          <label class="check-label"><input type="checkbox" id="evStalkOn" ${ev.stalker.enabled ? "checked" : ""} /> Вкл</label>
        </div>
        <p class="event-desc">Поднимается по Камере 03, заходит в коридор и начинает ломиться в дверь диспетчерской.</p>
        <div class="field" style="margin-bottom:8px">
          <label>Время появления на лестнице</label>
          <div class="time-row">
            <input type="range" min="40" max="330" id="evStalkMin" value="${ev.stalker.minute}" />
            <span class="time-pill" id="evStalkPill">${fmtTime(ev.stalker.minute)}</span>
          </div>
        </div>
        <div class="field">
          <label>Минут на лестнице перед коридором</label>
          <input type="number" min="4" max="30" id="evStalkStairs" value="${ev.stalker.stairs_minutes}" />
        </div>
      </div>

      <div class="event-card">
        <div class="event-card-head">
          <div class="event-card-title">👤 Стук в дверь диспетчерской</div>
          <label class="check-label"><input type="checkbox" id="evKnockOn" ${ev.silhouette_knock.enabled ? "checked" : ""} /> Вкл</label>
        </div>
        <p class="event-desc">Силуэт в глазке двери диспетчерской (без взлома, нагнетает паранойю).</p>
        <div class="time-row">
          <input type="range" min="30" max="335" id="evKnockMin" value="${ev.silhouette_knock.minute}" />
          <span class="time-pill" id="evKnockPill">${fmtTime(ev.silhouette_knock.minute)}</span>
        </div>
      </div>

      <div class="event-card">
        <div class="event-card-head">
          <div class="event-card-title">☎️ Итоговый звонок начальника</div>
          <label class="check-label"><input type="checkbox" id="evDebriefOn" ${ev.debrief.enabled ? "checked" : ""} /> Вкл</label>
        </div>
        <p class="event-desc">Разбор смены ближе к утру. Выключи, чтобы смена завершалась тихо (как в 5-й ночи).</p>
        <div class="time-row">
          <input type="range" min="280" max="348" id="evDebriefMin" value="${ev.debrief.minute}" />
          <span class="time-pill" id="evDebriefPill">${fmtTime(ev.debrief.minute)}</span>
        </div>
      </div>

      <div class="event-card">
        <div class="event-card-head">
          <div class="event-card-title">📹 Поломки камер</div>
          <button class="btn btn-sm btn-primary" id="btnAddFault">+ Поломка</button>
        </div>
        <p class="event-desc">В указанную минуту камера теряет сигнал до ручной перезагрузки.</p>
        <div id="faultsList" class="stack"></div>
      </div>
    `;

    const bindRange = (id, pillId, obj, key) => {
      $(id).addEventListener("input", (e) => {
        obj[key] = parseInt(e.target.value, 10) || 0;
        $(pillId).textContent = fmtTime(obj[key]);
        markDirty(true);
        renderTimeline();
      });
    };
    const bindCheck = (id, obj, key) => {
      $(id).addEventListener("change", (e) => {
        obj[key] = e.target.checked;
        markDirty(true);
        renderTimeline();
      });
    };

    bindCheck("#evOutageOn", ev.outage, "enabled");
    bindRange("#evOutageMin", "#evOutagePill", ev.outage, "minute");
    bindCheck("#evBaseOn", ev.basement_sleeper, "enabled");
    bindRange("#evBaseMin", "#evBasePill", ev.basement_sleeper, "minute");
    $("#evBaseDur").addEventListener("input", (e) => {
      ev.basement_sleeper.duration = parseInt(e.target.value, 10) || 30;
      markDirty(true);
    });
    bindCheck("#evStalkOn", ev.stalker, "enabled");
    bindRange("#evStalkMin", "#evStalkPill", ev.stalker, "minute");
    $("#evStalkStairs").addEventListener("input", (e) => {
      ev.stalker.stairs_minutes = parseInt(e.target.value, 10) || 10;
      markDirty(true);
    });
    bindCheck("#evKnockOn", ev.silhouette_knock, "enabled");
    bindRange("#evKnockMin", "#evKnockPill", ev.silhouette_knock, "minute");
    bindCheck("#evDebriefOn", ev.debrief, "enabled");
    bindRange("#evDebriefMin", "#evDebriefPill", ev.debrief, "minute");

    const drawCouriers = () => {
      const box = $("#couriersList");
      if (!ev.false_couriers.length) {
        box.innerHTML = `<div class="muted" style="font-size:12px;color:var(--muted)">Нет ложных курьеров</div>`;
        return;
      }
      box.innerHTML = ev.false_couriers
        .map(
          (m, idx) => `
        <div class="time-row">
          <input type="range" min="30" max="320" value="${m}" data-ci="${idx}" />
          <span class="time-pill">${fmtTime(m)}</span>
          <button class="btn btn-sm btn-danger" data-del-c="${idx}">✕</button>
        </div>`
        )
        .join("");
      box.querySelectorAll("[data-ci]").forEach((el) => {
        el.addEventListener("input", () => {
          const i = Number(el.dataset.ci);
          ev.false_couriers[i] = parseInt(el.value, 10) || 0;
          el.nextElementSibling.textContent = fmtTime(ev.false_couriers[i]);
          markDirty(true);
          renderTimeline();
        });
      });
      box.querySelectorAll("[data-del-c]").forEach((btn) => {
        btn.addEventListener("click", () => {
          ev.false_couriers.splice(Number(btn.dataset.delC), 1);
          markDirty(true);
          drawCouriers();
          renderTimeline();
        });
      });
    };
    $("#btnAddCourier").addEventListener("click", () => {
      ev.false_couriers.push(ev.false_couriers.length ? Math.min(310, ev.false_couriers.at(-1) + 90) : 120);
      markDirty(true);
      drawCouriers();
      renderTimeline();
    });
    drawCouriers();

    const drawFaults = () => {
      const box = $("#faultsList");
      if (!ev.camera_faults.length) {
        box.innerHTML = `<div style="font-size:12px;color:var(--muted)">Нет плановых поломок</div>`;
        return;
      }
      box.innerHTML = ev.camera_faults
        .map(
          (f, idx) => `
        <div class="time-row">
          <select data-fc="${idx}" style="background:var(--bg);color:var(--text);border:1px solid var(--border);border-radius:5px;padding:4px 6px">
            <option value="0" ${f.camera === 0 ? "selected" : ""}>Кам 01</option>
            <option value="1" ${f.camera === 1 ? "selected" : ""}>Кам 02</option>
            <option value="2" ${f.camera === 2 ? "selected" : ""}>Кам 03</option>
          </select>
          <input type="range" min="20" max="340" value="${f.minute}" data-fm="${idx}" />
          <span class="time-pill">${fmtTime(f.minute)}</span>
          <button class="btn btn-sm btn-danger" data-del-f="${idx}">✕</button>
        </div>`
        )
        .join("");
      box.querySelectorAll("[data-fc]").forEach((el) => {
        el.addEventListener("change", () => {
          ev.camera_faults[Number(el.dataset.fc)].camera = parseInt(el.value, 10) || 0;
          markDirty(true);
        });
      });
      box.querySelectorAll("[data-fm]").forEach((el) => {
        el.addEventListener("input", () => {
          const i = Number(el.dataset.fm);
          ev.camera_faults[i].minute = parseInt(el.value, 10) || 0;
          el.nextElementSibling.textContent = fmtTime(ev.camera_faults[i].minute);
          markDirty(true);
        });
      });
      box.querySelectorAll("[data-del-f]").forEach((btn) => {
        btn.addEventListener("click", () => {
          ev.camera_faults.splice(Number(btn.dataset.delF), 1);
          markDirty(true);
          drawFaults();
        });
      });
    };
    $("#btnAddFault").addEventListener("click", () => {
      ev.camera_faults.push({ minute: 160, camera: 1 });
      markDirty(true);
      drawFaults();
    });
    drawFaults();
  }

  function renderPersonalAndBriefing() {
    const n = currentNight();
    if (!n) return;
    n.personal_messages = n.personal_messages || [];
    n.briefing = n.briefing || [];

    const pHost = $("#personalEditor");
    if (!n.personal_messages.length) {
      pHost.innerHTML = `<div class="empty-state">Нет личных сообщений в этой ночи.</div>`;
    } else {
      pHost.innerHTML = n.personal_messages
        .map(
          (m, idx) => `
        <div class="sub-card" data-pi="${idx}">
          <div class="sub-card-head">
            <span>Сообщение #${idx + 1} · ${fmtTime(m.minute)}</span>
            <button class="btn btn-sm btn-danger" data-del-p="${idx}">Удалить</button>
          </div>
          <div class="form-grid">
            <div class="field">
              <label>Отправитель</label>
              <input type="text" data-pk="sender" value="${esc(m.sender || "Мистер Синий Кот")}" />
            </div>
            <div class="field">
              <label>Время</label>
              <div class="time-row">
                <input type="range" min="10" max="350" data-pk="minute" data-type="int" value="${Number(m.minute) || 120}" />
                <span class="time-pill">${fmtTime(m.minute)}</span>
              </div>
            </div>
            <div class="field full">
              <label>Текст сообщения</label>
              <textarea data-pk="text" style="min-height:54px">${esc(m.text)}</textarea>
            </div>
          </div>
          <div style="margin-top:8px">
            <div class="sub-card-head">
              <span>Варианты ответа игрока (${(m.replies || []).length})</span>
              <button class="btn btn-sm btn-ghost" data-add-pr="${idx}">+ Вариант</button>
            </div>
            ${(m.replies || [])
              .map(
                (r, ri) => `
              <div class="form-grid" style="margin-bottom:6px">
                <input type="text" data-pr="${idx}:${ri}:prompt" value="${esc(r.prompt ?? r[0] ?? "")}" placeholder="Кнопка игрока" />
                <div style="display:flex;gap:6px">
                  <input type="text" data-pr="${idx}:${ri}:answer" value="${esc(r.answer ?? r[1] ?? "")}" placeholder="Ответ собеседника" style="flex:1" />
                  <button class="btn btn-sm btn-danger" data-del-pr="${idx}:${ri}">✕</button>
                </div>
              </div>`
              )
              .join("")}
          </div>
        </div>`
        )
        .join("");

      pHost.querySelectorAll(".sub-card").forEach((card) => {
        const idx = Number(card.dataset.pi);
        const msg = n.personal_messages[idx];
        card.querySelectorAll("[data-pk]").forEach((el) => {
          el.addEventListener("input", () => {
            const v = el.dataset.type === "int" ? parseInt(el.value, 10) || 0 : el.value;
            msg[el.dataset.pk] = v;
            if (el.dataset.pk === "minute") el.nextElementSibling.textContent = fmtTime(v);
            markDirty(true);
            renderTimeline();
          });
        });
        card.querySelector("[data-del-p]").addEventListener("click", () => {
          n.personal_messages.splice(idx, 1);
          markDirty(true);
          renderPersonalAndBriefing();
          renderTimeline();
        });
        card.querySelector("[data-add-pr]").addEventListener("click", () => {
          msg.replies = msg.replies || [];
          msg.replies.push({ prompt: "", answer: "" });
          markDirty(true);
          renderPersonalAndBriefing();
        });
      });

      pHost.querySelectorAll("[data-pr]").forEach((el) => {
        el.addEventListener("input", () => {
          const [pi, ri, field] = el.dataset.pr.split(":");
          const msg = n.personal_messages[Number(pi)];
          if (Array.isArray(msg.replies[Number(ri)])) {
            msg.replies[Number(ri)] = { prompt: msg.replies[Number(ri)][0] || "", answer: msg.replies[Number(ri)][1] || "" };
          }
          msg.replies[Number(ri)][field] = el.value;
          markDirty(true);
        });
      });
      pHost.querySelectorAll("[data-del-pr]").forEach((btn) => {
        btn.addEventListener("click", () => {
          const [pi, ri] = btn.dataset.delPr.split(":");
          n.personal_messages[Number(pi)].replies.splice(Number(ri), 1);
          markDirty(true);
          renderPersonalAndBriefing();
        });
      });
    }

    const bHost = $("#briefingEditor");
    if (!n.briefing.length) {
      bHost.innerHTML = `<div class="empty-state">Инструктаж отключён (как в 5-й ночи). Нажми «+ Реплика», чтобы добавить.</div>`;
    } else {
      bHost.innerHTML = n.briefing
        .map(
          (b, idx) => `
        <div class="sub-card" data-bi="${idx}">
          <div class="sub-card-head">
            <span>Реплика #${idx + 1}</span>
            <button class="btn btn-sm btn-danger" data-del-b="${idx}">Удалить</button>
          </div>
          <div class="form-grid">
            <div class="field">
              <label>Вкладка</label>
              <select data-bk="app">
                ${["Dispatch", "Crews", "Cameras", "Monitoring", "Shop", "Police"]
                  .map((a) => `<option value="${a}" ${b.app === a ? "selected" : ""}>${a}</option>`)
                  .join("")}
              </select>
            </div>
            <div class="field">
              <label>Заголовок</label>
              <input type="text" data-bk="label" value="${esc(b.label)}" />
            </div>
            <div class="field full">
              <label>Текст начальника</label>
              <textarea data-bk="line">${esc(b.line)}</textarea>
            </div>
          </div>
        </div>`
        )
        .join("");
      bHost.querySelectorAll(".sub-card").forEach((card) => {
        const idx = Number(card.dataset.bi);
        card.querySelectorAll("[data-bk]").forEach((el) => {
          el.addEventListener("input", () => {
            n.briefing[idx][el.dataset.bk] = el.value;
            markDirty(true);
          });
        });
        card.querySelector("[data-del-b]").addEventListener("click", () => {
          n.briefing.splice(idx, 1);
          markDirty(true);
          renderPersonalAndBriefing();
        });
      });
    }
  }

  function renderCharacters() {
    $("#cntChars").textContent = String(state.characters.length);
    const needle = state.charFilter.trim().toLowerCase();
    const filtered = state.characters
      .map((ch, idx) => ({ ch, idx }))
      .filter(({ ch }) => !needle || (ch.name || "").toLowerCase().includes(needle) || (ch.street || "").toLowerCase().includes(needle));

    const list = $("#charList");
    if (!filtered.length) {
      list.innerHTML = `<div class="empty-state">Персонажи не найдены.</div>`;
    } else {
      list.innerHTML = filtered
        .map(
          ({ ch, idx }) => `
        <button class="list-item ${idx === state.selectedCharIdx ? "active" : ""}" data-ci="${idx}">
          <div class="list-item-top">
            <span class="list-item-name">${esc(ch.name || "Без имени")}</span>
            <span class="mini-tag">${ch.avatar === "feminine" ? "Ж" : "М"}</span>
          </div>
          <div class="list-item-sub">${esc(ch.street || ch.address || "Без адреса")}</div>
        </button>`
        )
        .join("");
      list.querySelectorAll(".list-item").forEach((btn) => {
        btn.addEventListener("click", () => {
          state.selectedCharIdx = Number(btn.dataset.ci);
          renderCharacters();
        });
      });
    }

    const ed = $("#charEditor");
    const ch = state.characters[state.selectedCharIdx];
    if (!ch) {
      ed.innerHTML = `<div class="empty-state">Выбери или создай персонажа слева.</div>`;
      return;
    }
    ed.innerHTML = `
      <div class="section-title">
        <span>Карточка персонажа</span>
        <div style="display:flex;gap:6px">
          <button class="btn btn-sm btn-primary" id="btnSaveChars">Сохранить базу</button>
          <button class="btn btn-sm btn-danger" id="btnDelChar">Удалить</button>
        </div>
      </div>
      <div class="form-grid">
        <div class="field">
          <label>Имя персонажа</label>
          <input type="text" data-ck="name" value="${esc(ch.name)}" />
        </div>
        <div class="field">
          <label>Аватар</label>
          <select data-ck="avatar">
            <option value="masculine" ${ch.avatar === "masculine" ? "selected" : ""}>Мужской</option>
            <option value="feminine" ${ch.avatar === "feminine" ? "selected" : ""}>Женский</option>
          </select>
        </div>
        <div class="field">
          <label>Голос</label>
          <select data-ck="voice">
            <option value="male" ${ch.voice !== "female" ? "selected" : ""}>Мужской</option>
            <option value="female" ${ch.voice === "female" ? "selected" : ""}>Женский</option>
          </select>
        </div>
        <div class="field">
          <label>ID адреса</label>
          <input type="text" list="addressList" data-ck="address" value="${esc(ch.address)}" />
        </div>
        <div class="field">
          <label>Улица и дом</label>
          <input type="text" data-ck="street" value="${esc(ch.street)}" />
        </div>
        <div class="field">
          <label>Квартира / место</label>
          <input type="text" data-ck="unit" value="${esc(ch.unit)}" />
        </div>
        <div class="field full">
          <label>Заметки о персонаже (сюжетные крючки, связи)</label>
          <textarea data-ck="notes">${esc(ch.notes)}</textarea>
        </div>
      </div>
    `;
    ed.querySelectorAll("[data-ck]").forEach((el) => {
      el.addEventListener("input", () => {
        ch[el.dataset.ck] = el.value;
        markDirty(true);
      });
    });
    $("#btnSaveChars").addEventListener("click", saveCharacters);
    $("#btnDelChar").addEventListener("click", () => {
      if (!confirm(`Удалить персонажа «${ch.name}»?`)) return;
      state.characters.splice(state.selectedCharIdx, 1);
      state.selectedCharIdx = Math.max(0, state.selectedCharIdx - 1);
      saveCharacters();
      renderCharacters();
    });
  }

  function switchTab(tab) {
    state.activeTab = tab;
    $("#mainTabs").querySelectorAll(".tab").forEach((t) => t.classList.toggle("active", t.dataset.tab === tab));
    document.querySelectorAll(".tab-panel").forEach((p) => p.classList.toggle("active", p.id === `tab-${tab}`));
    if (tab === "events") renderEvents();
    else if (tab === "personal") renderPersonalAndBriefing();
    else if (tab === "characters") renderCharacters();
    else renderCases();
  }

  function renderAll() {
    renderAddressList();
    renderNightStrip();
    renderNightHeader();
    renderTimeline();
    switchTab(state.activeTab);
  }

  async function saveNight() {
    const n = currentNight();
    if (!n) return;
    n.cases.sort((a, b) => (Number(a.minute) || 0) - (Number(b.minute) || 0));
    const res = await api(`/api/nights/${n.shift}`, { method: "POST", body: JSON.stringify(n) });
    if (!res.ok) {
      toast(res.error || "Ошибка сохранения", true);
      return;
    }
    await api("/api/characters", { method: "POST", body: JSON.stringify(state.characters) });
    Object.assign(n, res.night);
    markDirty(false);
    renderNightStrip();
    renderNightHeader();
    const errs = (res.issues || []).filter((x) => x.level === "error").length;
    toast(errs ? `Сохранено, но найдено ошибок: ${errs}` : `Ночь ${n.shift} сохранена в data/story/nights/night_${n.shift}.json`);
  }

  async function saveCharacters() {
    const res = await api("/api/characters", { method: "POST", body: JSON.stringify(state.characters) });
    if (res.ok) toast(`База персонажей сохранена (${res.count})`);
    else toast("Ошибка сохранения персонажей", true);
  }

  async function showValidation() {
    const n = currentNight();
    if (!n) return;
    const res = await api("/api/validate", { method: "POST", body: JSON.stringify(n) });
    const issues = res.issues || [];
    $("#modalTitle").textContent = `Проверка ночи ${n.shift}`;
    $("#modalBody").innerHTML = issues.length
      ? issues.map((i) => `<div class="issue-row ${i.level}">${esc(i.text)}</div>`).join("")
      : `<div class="issue-row info">Проблем не найдено — ночь готова к запуску!</div>`;
    $("#modalBackdrop").classList.remove("hidden");
  }

  // Global bindings
  $("#mainTabs").querySelectorAll(".tab").forEach((btn) => {
    btn.addEventListener("click", () => switchTab(btn.dataset.tab));
  });
  $("#nightTitle").addEventListener("input", (e) => {
    const n = currentNight();
    if (n) {
      n.title = e.target.value;
      markDirty(true);
    }
  });
  $("#btnSave").addEventListener("click", saveNight);
  $("#btnValidate").addEventListener("click", showValidation);
  $("#btnNewNight").addEventListener("click", async () => {
    const res = await api("/api/nights/new", { method: "POST", body: JSON.stringify({}) });
    if (res.ok) {
      toast(`Создана Ночь ${res.night.shift}`);
      await loadState(res.night.shift);
    }
  });
  $("#btnCloneNight").addEventListener("click", async () => {
    const n = currentNight();
    if (!n) return;
    const res = await api("/api/nights/new", { method: "POST", body: JSON.stringify({ clone_from: n.shift }) });
    if (res.ok) {
      toast(`Создана копия: Ночь ${res.night.shift}`);
      await loadState(res.night.shift);
    }
  });
  $("#btnResetOrDelete").addEventListener("click", async () => {
    const n = currentNight();
    if (!n) return;
    const msg = n.builtin
      ? `Сбросить Ночь ${n.shift} к оригинальным данным из кода игры?`
      : `Удалить Ночь ${n.shift} навсегда?`;
    if (!confirm(msg)) return;
    const res = await api(`/api/nights/${n.shift}`, { method: "DELETE" });
    if (res.ok) {
      toast(n.builtin ? `Ночь ${n.shift} сброшена к оригиналу` : `Ночь ${n.shift} удалена`);
      await loadState(n.builtin ? n.shift : Math.max(1, n.shift - 1));
    }
  });
  $("#btnLaunch").addEventListener("click", async () => {
    if (state.dirty) await saveNight();
    const res = await api("/api/launch-game", { method: "POST", body: "{}" });
    if (res.ok) toast("Запускаю Text Me Please в Godot…");
    else toast(res.error || "Не удалось запустить Godot", true);
  });
  $("#btnAddCase").addEventListener("click", () => {
    const n = currentNight();
    if (!n) return;
    const nextMin = n.cases.length ? Math.min(310, Number(n.cases.at(-1).minute) + 45) : 30;
    n.cases.push({
      id: `n${n.shift}-case-${n.cases.length + 1}`,
      minute: nextMin,
      name: "Новый жилец",
      avatar: "masculine",
      address: "",
      street: "",
      unit: "",
      issue: "",
      phone: false,
      voice: "male",
      crew: "Electric 01",
      police: false,
      no_crew: false,
      priority: "normal",
      window: 0,
      text: "",
      done: "",
      expiry: "",
      success_resolution: "",
      questions: [],
    });
    state.selectedCaseIdx = n.cases.length - 1;
    markDirty(true);
    renderCases();
    renderTimeline();
  });
  $("#btnAddPersonal").addEventListener("click", () => {
    const n = currentNight();
    if (!n) return;
    n.personal_messages = n.personal_messages || [];
    n.personal_messages.push({ minute: 120, sender: "Мистер Синий Кот", text: "", replies: [] });
    markDirty(true);
    renderPersonalAndBriefing();
    renderTimeline();
  });
  $("#btnAddBrief").addEventListener("click", () => {
    const n = currentNight();
    if (!n) return;
    n.briefing = n.briefing || [];
    n.briefing.push({ app: "Dispatch", label: "Инструктаж", line: "", steps: [] });
    markDirty(true);
    renderPersonalAndBriefing();
  });
  $("#btnAddChar").addEventListener("click", () => {
    state.characters.push({
      id: `char-${Date.now()}`,
      name: "Новый персонаж",
      avatar: "masculine",
      voice: "male",
      address: "",
      street: "",
      unit: "",
      notes: "",
    });
    state.selectedCharIdx = state.characters.length - 1;
    markDirty(true);
    renderCharacters();
  });
  $("#charSearch").addEventListener("input", (e) => {
    state.charFilter = e.target.value;
    renderCharacters();
  });
  $("#modalClose").addEventListener("click", () => $("#modalBackdrop").classList.add("hidden"));
  $("#modalBackdrop").addEventListener("click", (e) => {
    if (e.target.id === "modalBackdrop") $("#modalBackdrop").classList.add("hidden");
  });

  window.addEventListener("keydown", (e) => {
    if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "s") {
      e.preventDefault();
      saveNight();
    }
  });
  let resizeTimer = null;
  window.addEventListener("resize", () => {
    clearTimeout(resizeTimer);
    resizeTimer = setTimeout(renderTimeline, 120);
  });

  loadState();
})();
