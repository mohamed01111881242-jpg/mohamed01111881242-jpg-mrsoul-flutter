/* Mawa3edak Pharma — private media + in-app notifications */
(() => {
  const SUPABASE_URL = "https://fsyfuscyctoblubatcxe.supabase.co", SUPABASE_KEY = "sb_publishable__QR2woMXJKQUDfEbePjMUw_tZna2XdX";
  const BUCKET = "mawedak-private-files", MAX_BYTES = 10 * 1024 * 1024;
  const ROLE_INFO = {
    doctor: { title: "مرفقات الكشف والروشتة", help: "ارفق صورة الروشتة أو مستند الكشف المرتبط بالموعد." },
    patient: { title: "تصوير الروشتة والملفات الطبية", help: "صوّر الروشتة أو ارفع تقريرًا طبيًا مرتبطًا بموعدك." },
    pharmacy: { title: "صور الأصناف والفواتير", help: "ارفق صور الأصناف أو فاتورة التجهيز المرتبطة بعرض الصيدلية." },
    courier: { title: "إثبات الاستلام والتسليم", help: "ارفق صورة إثبات الاستلام أو التسليم المرتبطة بمهمة التوصيل." }
  };
  const path = location.pathname.toLowerCase();
  const role = path.includes("/doctor/") ? "doctor" : path.includes("/patient/") ? "patient" : path.includes("/pharmacy/") ? "pharmacy" : path.includes("/courier/") ? "courier" : null;
  if (!role || document.getElementById("mpMediaLauncher")) return;
  const loadSdk = () => new Promise((resolve, reject) => {
    if (window.supabase && window.supabase.createClient) return resolve();
    const s = document.createElement("script"); s.src = "https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2";
    s.onload = resolve; s.onerror = () => reject(new Error("تعذر تحميل مكتبة الاتصال الآمن.")); document.head.appendChild(s);
  });
  const css = document.createElement("style");
  css.textContent = "#mpMediaLauncher{position:fixed;z-index:9000;left:16px;bottom:16px;border:0;border-radius:999px;background:#087f83;color:#fff;padding:13px 17px;font:600 14px Tahoma,Arial;box-shadow:0 8px 28px #12324738;cursor:pointer}#mpMediaOverlay{position:fixed;z-index:9001;inset:0;background:#102b3dcc;display:none;align-items:center;justify-content:center;padding:12px;font-family:Tahoma,Arial}#mpMediaCard{width:min(100%,620px);max-height:92vh;overflow:auto;background:#fff;border-radius:18px;padding:18px;color:#1d2c3a;box-shadow:0 18px 60px #061c2a55}#mpMediaCard *{box-sizing:border-box}#mpMediaCard h2{font-size:19px;margin:0}#mpMediaCard p{font-size:12px;line-height:1.9;color:#718096}.mpMediaHead{display:flex;align-items:center;justify-content:space-between;gap:10px}.mpMediaTabs{display:flex;gap:8px;margin:14px 0}.mpMediaTabs button,.mpMediaBtn{border:0;border-radius:9px;padding:10px 13px;background:#eaf3f4;color:#126b70;font:inherit;cursor:pointer}.mpMediaTabs button.active,.mpMediaBtn.primary{background:#087f83;color:white}.mpMediaField{display:grid;gap:7px;margin:12px 0;font-size:13px}.mpMediaField select{width:100%;padding:11px;border:1px solid #dce5eb;border-radius:9px;font:inherit;background:white}.mpMediaActions{display:flex;gap:8px;flex-wrap:wrap;margin:12px 0}.mpMediaStatus{padding:10px;border-radius:9px;background:#eef6f8;color:#496271;font-size:12px;line-height:1.8;margin:10px 0}.mpMediaStatus.error{background:#fff0f0;color:#a33}.mpMediaList{display:grid;gap:8px;margin-top:12px}.mpMediaFile,.mpMediaNotice{border:1px solid #e5ebef;border-radius:10px;padding:10px;font-size:12px;line-height:1.8;overflow-wrap:anywhere}.mpMediaFile a{color:#087f83}.mpMediaNotice.unread{border-color:#8ccdc5;background:#f2fbf9}.mpMediaNotice time{display:block;color:#82909c;font-size:10px}#mpCameraDialog{position:fixed;z-index:9003;inset:0;background:#081d2bee;display:none;align-items:center;justify-content:center;padding:14px}#mpCameraBox{width:min(100%,520px);background:white;border-radius:15px;padding:14px}#mpCameraVideo{width:100%;max-height:65vh;background:#111;border-radius:10px;object-fit:contain}@media(max-width:520px){#mpMediaCard{padding:14px}.mpMediaActions>*{flex:1}#mpMediaLauncher{left:10px;bottom:10px}}";
  document.head.appendChild(css);
  const launcher = document.createElement("button"); launcher.id = "mpMediaLauncher"; launcher.type = "button"; launcher.textContent = "📎 المرفقات والإشعارات"; document.body.appendChild(launcher);
  const overlay = document.createElement("div"); overlay.id = "mpMediaOverlay";
  overlay.innerHTML = '<section id="mpMediaCard" role="dialog" aria-modal="true" aria-label="المرفقات والإشعارات"><div class="mpMediaHead"><h2>' + ROLE_INFO[role].title + '</h2><button type="button" class="mpMediaBtn" id="mpMediaClose">إغلاق</button></div><div class="mpMediaTabs" id="mpMediaTabs"><button type="button" class="active" data-tab="files">ملفاتي</button><button type="button" data-tab="notices">الإشعارات <span id="mpUnreadCount"></span></button></div><section id="mpFilesPane"><p>' + ROLE_INFO[role].help + ' الملفات تحفظ في مساحة خاصة ولا يراها إلا أطراف السجل المصرح لهم.</p><label class="mpMediaField">اختر الموعد أو الطلب المرتبط بالملف<select id="mpRecordSelect"><option value="">جارٍ تحميل السجلات…</option></select></label><div class="mpMediaActions"><button type="button" class="mpMediaBtn primary" id="mpCameraOpen">📷 فتح الكاميرا</button><button type="button" class="mpMediaBtn" id="mpFileOpen">رفع صورة أو PDF</button></div><input id="mpFileInput" type="file" accept="image/jpeg,image/png,image/webp,application/pdf" hidden><input id="mpCameraFallback" type="file" accept="image/*" capture="environment" hidden><div id="mpUploadStatus" class="mpMediaStatus">الحد الأقصى للملف 10 ميجابايت. الأنواع المدعومة: JPG وPNG وWebP وPDF.</div><div class="mpMediaList" id="mpExistingFiles"></div></section><section id="mpNoticesPane" hidden><p>إشعارات الحساب المرسلة من الإدارة أو الناتجة عن إجراءات المنصة.</p><div class="mpMediaList" id="mpNoticeList">جارٍ تحميل الإشعارات…</div></section></section>';
  document.body.appendChild(overlay);
  const camera = document.createElement("div"); camera.id = "mpCameraDialog";
  camera.innerHTML = '<section id="mpCameraBox"><div class="mpMediaHead"><b>التصوير بالكاميرا</b><button type="button" class="mpMediaBtn" id="mpCameraClose">إغلاق</button></div><video id="mpCameraVideo" autoplay playsinline></video><div class="mpMediaActions"><button type="button" class="mpMediaBtn primary" id="mpCameraCapture">التقاط الصورة</button></div><p>تأكد من وضوح الصورة وعدم ظهور مستندات تخص أشخاصًا آخرين.</p></section>'; document.body.appendChild(camera);
  const $ = id => document.getElementById(id);
  let sb = null, authUser = null, profile = null, cameraStream = null, records = [];
  function setStatus(message, isError) { const el = $("mpUploadStatus"); el.textContent = message; el.className = "mpMediaStatus" + (isError ? " error" : ""); }
  function formatDate(value) { return new Date(value).toLocaleString("ar-EG", { dateStyle: "medium", timeStyle: "short" }); }
  function fileExt(file) { const parts = (file.name || "").split("."); return (parts.length > 1 ? parts.pop() : (file.type === "application/pdf" ? "pdf" : "jpg")).toLowerCase().replace(/[^a-z0-9]/g, ""); }
  async function initClient() {
    await loadSdk(); sb = window.supabase.createClient(SUPABASE_URL, SUPABASE_KEY);
    const { data: userData, error: userError } = await sb.auth.getUser();
    if (userError || !userData || !userData.user) throw new Error("سجّل الدخول من حسابك أولًا ثم افتح المرفقات.");
    authUser = userData.user;
    const { data, error } = await sb.from("profiles").select("id,role,full_name,is_active").eq("user_id", authUser.id).maybeSingle();
    if (error) throw error; if (!data || data.role !== role || !data.is_active) throw new Error("هذا الحساب غير مفعل أو لا يطابق نوع الصفحة."); profile = data;
  }
  async function loadRecords() {
    const select = $("mpRecordSelect"); select.innerHTML = '<option value="">اختر سجلًا…</option>';
    if (role === "doctor" || role === "patient") {
      const key = role === "doctor" ? "doctor_id" : "patient_id";
      const { data, error } = await sb.from("appointments").select("id,starts_at,status").eq(key, profile.id).order("starts_at", { ascending: false }).limit(60);
      if (error) throw error; records = (data || []).map(x => ({ id: x.id, type: "appointment", label: "موعد " + formatDate(x.starts_at) + " — " + x.status }));
    } else if (role === "courier") {
      const { data, error } = await sb.from("delivery_jobs").select("id,status,created_at").eq("courier_profile_id", profile.id).order("created_at", { ascending: false }).limit(60);
      if (error) throw error; records = (data || []).map(x => ({ id: x.id, type: "delivery_job", label: "مهمة توصيل " + x.status + " — " + formatDate(x.created_at) }));
    } else if (role === "pharmacy") {
      const { data: pharmacyRows, error: pharmacyError } = await sb.from("pharmacies").select("id").eq("profile_id", profile.id).limit(10);
      if (pharmacyError) throw pharmacyError; const ids = (pharmacyRows || []).map(x => x.id);
      if (ids.length) { const { data, error } = await sb.from("pharmacy_quotes").select("id,status,submitted_at,pharmacy_id").in("pharmacy_id", ids).order("submitted_at", { ascending: false }).limit(60); if (error) throw error; records = (data || []).map(x => ({ id: x.id, type: "pharmacy_quote", label: "عرض صيدلية " + x.status + " — " + (x.submitted_at ? formatDate(x.submitted_at) : "قيد التجهيز") })); }
    }
    records.forEach(x => { const option = document.createElement("option"); option.value = x.type + ":" + x.id; option.textContent = x.label; select.appendChild(option); });
    if (!records.length) select.innerHTML = '<option value="">لا توجد مواعيد أو طلبات متاحة للربط حتى الآن</option>'; await loadAttachments();
  }
  async function selectedRecord() {
    const value = $("mpRecordSelect").value; if (!value) throw new Error("اختر الموعد أو الطلب المرتبط بالملف.");
    const pair = value.split(":"), type = pair[0], id = pair[1]; if (!records.some(x => x.type === type && x.id === id)) throw new Error("السجل المختار غير صالح.");
    if ((role === "doctor" || role === "patient") && type === "appointment") { const { data } = await sb.from("prescriptions").select("id").eq("appointment_id", id).maybeSingle(); if (data && data.id) return { type: "prescription", id: data.id }; }
    return { type, id };
  }
  async function loadAttachments() {
    const box = $("mpExistingFiles"), value = $("mpRecordSelect").value;
    if (!value) { box.textContent = "ستظهر المرفقات هنا بعد اختيار سجل."; return; }
    const pair = value.split(":"), type = pair[0], id = pair[1];
    const { data: baseFiles, error: baseError } = await sb.from("workflow_attachments").select("id,attachment_kind,file_path,mime_type,created_at").eq("record_type", type).eq("record_id", id).order("created_at", { ascending: false }).limit(30);
    if (baseError) { box.textContent = "تعذر تحميل المرفقات: " + baseError.message; return; }
    let items = baseFiles || [];
    if ((role === "doctor" || role === "patient") && type === "appointment") {
      const { data: prescription } = await sb.from("prescriptions").select("id").eq("appointment_id", id).maybeSingle();
      if (prescription && prescription.id) {
        const { data: rxFiles, error: rxError } = await sb.from("workflow_attachments").select("id,attachment_kind,file_path,mime_type,created_at").eq("record_type", "prescription").eq("record_id", prescription.id).order("created_at", { ascending: false }).limit(30);
        if (!rxError && rxFiles) items = items.concat(rxFiles);
      }
    }
    items.sort((a,b) => new Date(b.created_at) - new Date(a.created_at));
    renderAttachments(items, box);
  }
  async function renderAttachments(items, box) {
    box.innerHTML = ""; if (!items.length) { box.textContent = "لا توجد مرفقات لهذا السجل حتى الآن."; return; }
    for (const item of items) { const row = document.createElement("div"); row.className = "mpMediaFile"; const name = document.createElement("div"); name.textContent = (item.attachment_kind === "photo" ? "صورة" : "مستند") + " · " + formatDate(item.created_at); row.appendChild(name); const { data, error } = await sb.storage.from(BUCKET).createSignedUrl(item.file_path, 60); if (!error && data && data.signedUrl) { const link = document.createElement("a"); link.href = data.signedUrl; link.target = "_blank"; link.rel = "noopener"; link.textContent = item.mime_type === "application/pdf" ? "فتح ملف PDF" : "عرض الصورة"; row.appendChild(link); } else { const muted = document.createElement("span"); muted.textContent = "لا يمكن عرض الملف لهذا الحساب."; row.appendChild(muted); } box.appendChild(row); }
  }
  async function uploadFile(file) {
    try {
      if (!file) return; if (file.size > MAX_BYTES) throw new Error("حجم الملف أكبر من 10 ميجابايت.");
      if (!["image/jpeg", "image/png", "image/webp", "application/pdf"].includes(file.type)) throw new Error("نوع الملف غير مدعوم. استخدم JPG أو PNG أو WebP أو PDF.");
      const rec = await selectedRecord(); setStatus("جارٍ رفع الملف إلى المساحة الخاصة…");
      const nonce = (crypto.randomUUID ? crypto.randomUUID() : Math.random().toString(36).slice(2));
      const storagePath = authUser.id + "/" + role + "/" + rec.type + "/" + rec.id + "/" + Date.now() + "-" + nonce + "." + fileExt(file);
      const { error: uploadError } = await sb.storage.from(BUCKET).upload(storagePath, file, { contentType: file.type, upsert: false }); if (uploadError) throw uploadError;
      const { error: metaError } = await sb.from("workflow_attachments").insert({ record_type: rec.type, record_id: rec.id, uploaded_by: profile.id, attachment_kind: file.type.startsWith("image/") ? "photo" : "document", file_path: storagePath, mime_type: file.type });
      if (metaError) { await sb.storage.from(BUCKET).remove([storagePath]); throw metaError; }
      setStatus("تم رفع الملف وحفظه بأمان وربطه بالسجل المحدد."); await loadAttachments();
    } catch (error) { setStatus(error.message || "تعذر رفع الملف.", true); }
    finally { $("mpFileInput").value = ""; $("mpCameraFallback").value = ""; }
  }
  async function openCamera() {
    try { if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) { $("mpCameraFallback").click(); return; } cameraStream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: { ideal: "environment" } }, audio: false }); $("mpCameraVideo").srcObject = cameraStream; camera.style.display = "flex"; }
    catch (error) { setStatus("تعذر فتح الكاميرا. اسمح للمتصفح باستخدام الكاميرا أو استخدم زر رفع صورة من الجهاز.", true); $("mpCameraFallback").click(); }
  }
  function closeCamera() { if (cameraStream) cameraStream.getTracks().forEach(track => track.stop()); cameraStream = null; $("mpCameraVideo").srcObject = null; camera.style.display = "none"; }
  async function capturePhoto() {
    const video = $("mpCameraVideo"); if (!video.videoWidth) { setStatus("الكاميرا لم تصبح جاهزة بعد.", true); return; }
    const canvas = document.createElement("canvas"); canvas.width = video.videoWidth; canvas.height = video.videoHeight; canvas.getContext("2d").drawImage(video, 0, 0);
    const blob = await new Promise(resolve => canvas.toBlob(resolve, "image/jpeg", .88)); closeCamera(); if (!blob) { setStatus("تعذر التقاط الصورة.", true); return; }
    await uploadFile(new File([blob], "mawedak-" + Date.now() + ".jpg", { type: "image/jpeg" }));
  }
  async function loadNotifications() {
    const box = $("mpNoticeList"); box.textContent = "جارٍ تحميل الإشعارات…";
    const { data, error } = await sb.from("notifications").select("id,event_type,title,message,created_at,read_at").eq("recipient_profile_id", profile.id).order("created_at", { ascending: false }).limit(30);
    if (error) { box.textContent = "تعذر تحميل الإشعارات: " + error.message; return; }
    const unread = (data || []).filter(x => !x.read_at).length; $("mpUnreadCount").textContent = unread ? "(" + unread + ")" : ""; box.innerHTML = "";
    if (!data || !data.length) { box.textContent = "لا توجد إشعارات حتى الآن."; return; }
    for (const item of data) { const row = document.createElement("article"); row.className = "mpMediaNotice" + (!item.read_at ? " unread" : ""); const title = document.createElement("b"); title.textContent = item.title; const message = document.createElement("div"); message.textContent = item.message; const time = document.createElement("time"); time.textContent = formatDate(item.created_at); row.append(title, message, time); if (!item.read_at) { const mark = document.createElement("button"); mark.className = "mpMediaBtn"; mark.type = "button"; mark.textContent = "تحديد كمقروء"; mark.onclick = async () => { const { error: updateError } = await sb.from("notifications").update({ read_at: new Date().toISOString() }).eq("id", item.id).eq("recipient_profile_id", profile.id); if (updateError) alert(updateError.message); else await loadNotifications(); }; row.appendChild(mark); } box.appendChild(row); }
  }
  async function openPanel() {
    overlay.style.display = "flex";
    try { if (!sb) { setStatus("جارٍ التحقق من الحساب…"); await initClient(); await loadRecords(); await loadNotifications(); } }
    catch (error) { setStatus(error.message || "تعذر فتح المرفقات.", true); $("mpRecordSelect").innerHTML = '<option value="">تعذر تحميل السجلات</option>'; }
  }
  launcher.addEventListener("click", openPanel);
  $("mpMediaClose").addEventListener("click", () => overlay.style.display = "none");
  overlay.addEventListener("click", event => { if (event.target === overlay) overlay.style.display = "none"; });
  $("mpMediaTabs").querySelectorAll("button").forEach(button => button.addEventListener("click", () => { $("mpMediaTabs").querySelectorAll("button").forEach(x => x.classList.toggle("active", x === button)); $("mpFilesPane").hidden = button.dataset.tab !== "files"; $("mpNoticesPane").hidden = button.dataset.tab !== "notices"; if (button.dataset.tab === "notices" && sb) loadNotifications(); }));
  $("mpFileOpen").addEventListener("click", () => $("mpFileInput").click()); $("mpFileInput").addEventListener("change", event => uploadFile(event.target.files && event.target.files[0]));
  $("mpCameraFallback").addEventListener("change", event => uploadFile(event.target.files && event.target.files[0])); $("mpCameraOpen").addEventListener("click", openCamera);
  $("mpCameraClose").addEventListener("click", closeCamera); $("mpCameraCapture").addEventListener("click", capturePhoto); $("mpRecordSelect").addEventListener("change", () => { if (sb) loadAttachments(); });
  window.addEventListener("pagehide", closeCamera);
})();
/* Load the account-level notification settings and foreground Realtime listener. */
(() => {
  const script = document.createElement("script");
  script.src = "/prototype/shared/notification-preferences.js";
  script.defer = true;
  document.head.appendChild(script);
})();
