/* Mawa3edak Pharma — user notification preferences + foreground Realtime */
(() => {
  if (window.__mawedakNotificationPreferencesLoaded) return;
  window.__mawedakNotificationPreferencesLoaded = true;
  const URL = "https://fsyfuscyctoblubatcxe.supabase.co";
  const KEY = "sb_publishable__QR2woMXJKQUDfEbePjMUw_tZna2XdX";
  const client = window.__mawedakNotificationClient || (window.__mawedakNotificationClient = window.supabase.createClient(URL, KEY));
  const style = document.createElement("style");
  style.textContent = `
    #mpNotifyPrefsButton{position:fixed;z-index:8998;right:16px;bottom:16px;border:0;border-radius:999px;background:#123247;color:#fff;padding:12px 15px;font:600 13px Tahoma,Arial;box-shadow:0 8px 24px #12324730;cursor:pointer}
    #mpNotifyPrefsOverlay{position:fixed;z-index:8999;inset:0;background:#102b3dcc;display:none;align-items:center;justify-content:center;padding:12px;font-family:Tahoma,Arial}
    #mpNotifyPrefsCard{width:min(100%,620px);max-height:92vh;overflow:auto;background:#fff;border-radius:18px;padding:18px;color:#1d2c3a;box-shadow:0 18px 60px #061c2a55}
    #mpNotifyPrefsCard *{box-sizing:border-box}
    #mpNotifyPrefsCard h2{font-size:19px;margin:0}
    #mpNotifyPrefsCard p{font-size:12px;line-height:1.9;color:#718096}
    .mpnp-head{display:flex;align-items:center;justify-content:space-between;gap:10px}
    .mpnp-btn{border:0;border-radius:9px;padding:10px 13px;background:#eaf3f4;color:#126b70;font:inherit;cursor:pointer}
    .mpnp-btn.primary{background:#087f83;color:#fff}
    .mpnp-grid{display:grid;grid-template-columns:1fr 1fr;gap:9px;margin:14px 0}
    .mpnp-toggle{display:flex;align-items:center;justify-content:space-between;gap:10px;border:1px solid #e5ebef;border-radius:10px;padding:11px;font-size:12px}
    .mpnp-toggle input{width:18px;height:18px;accent-color:#087f83}
    .mpnp-row{display:flex;gap:9px;align-items:center;flex-wrap:wrap;margin:12px 0}
    .mpnp-row label{font-size:12px;color:#526674}
    .mpnp-row input[type=time]{padding:9px;border:1px solid #dce5eb;border-radius:8px}
    .mpnp-note{padding:11px;border-radius:10px;background:#fff8e9;color:#76521a;font-size:12px;line-height:1.8;margin:12px 0}
    .mpnp-status{font-size:12px;line-height:1.8;color:#526674;margin:10px 0;min-height:22px}
    .mpnp-device{border:1px solid #e5ebef;border-radius:9px;padding:10px;margin:7px 0;font-size:12px;display:flex;justify-content:space-between;gap:10px;align-items:center}
    #mpNotifyToast{position:fixed;z-index:10000;top:14px;left:14px;max-width:min(92vw,360px);background:#123247;color:#fff;border-radius:12px;padding:12px 15px;box-shadow:0 8px 28px #061c2a44;font:13px/1.8 Tahoma,Arial;display:none}
    @media(max-width:520px){#mpNotifyPrefsCard{padding:14px}.mpnp-grid{grid-template-columns:1fr}#mpNotifyPrefsButton{right:10px;bottom:10px}}
  `;
  document.head.appendChild(style);
  const button=document.createElement("button");button.id="mpNotifyPrefsButton";button.type="button";button.textContent="⚙️ إعدادات التنبيه";document.body.appendChild(button);
  const overlay=document.createElement("div");overlay.id="mpNotifyPrefsOverlay";
  overlay.innerHTML=`
    <section id="mpNotifyPrefsCard" role="dialog" aria-modal="true" aria-label="إعدادات الإشعارات">
      <div class="mpnp-head"><h2>إعدادات الإشعارات</h2><button class="mpnp-btn" id="mpnpClose" type="button">إغلاق</button></div>
      <p>تحكم في أنواع التنبيهات التي تظهر داخل حسابك. إعداداتك خاصة بحسابك الحالي.</p>
      <div class="mpnp-grid">
        <label class="mpnp-toggle">إشعارات داخل المنصة <input id="mpnpInApp" type="checkbox"></label>
        <label class="mpnp-toggle">صوت التنبيه أثناء فتح الصفحة <input id="mpnpSound" type="checkbox"></label>
        <label class="mpnp-toggle">إشعارات الهاتف في الخلفية <input type="checkbox" disabled></label>
        <label class="mpnp-toggle">تحديثات المواعيد <input id="mpnpAppointments" type="checkbox"></label>
        <label class="mpnp-toggle">تحديثات الروشتات <input id="mpnpPrescriptions" type="checkbox"></label>
        <label class="mpnp-toggle">تحديثات الصيدلية <input id="mpnpPharmacy" type="checkbox"></label>
        <label class="mpnp-toggle">تحديثات التوصيل <input id="mpnpDelivery" type="checkbox"></label>
        <label class="mpnp-toggle">أمان الحساب <input id="mpnpSecurity" type="checkbox"></label>
        <label class="mpnp-toggle">إعلانات النظام <input id="mpnpSystem" type="checkbox"></label>
        <label class="mpnp-toggle">رسائل تسويقية اختيارية <input id="mpnpMarketing" type="checkbox"></label>
        <label class="mpnp-toggle">ساعات الهدوء <input id="mpnpQuiet" type="checkbox"></label>
      </div>
      <div class="mpnp-row"><label>من <input id="mpnpQuietStart" type="time" value="22:00"></label><label>إلى <input id="mpnpQuietEnd" type="time" value="08:00"></label><span style="font-size:11px;color:#718096">التوقيت: القاهرة</span></div>
      <div class="mpnp-note">إشعارات الهاتف في الخلفية غير مفعّلة بعد. لم نطلب إذن الإشعارات ولم نسجل جهازًا قبل تجهيز مفاتيح خدمة Push الآمنة. الصوت هنا يعمل أثناء فتح الصفحة فقط.</div>
      <div class="mpnp-row"><button class="mpnp-btn primary" id="mpnpSave" type="button">حفظ التفضيلات</button><span class="mpnp-status" id="mpnpStatus" role="status" aria-live="polite"></span></div>
      <h3 style="font-size:14px;margin:18px 0 8px">الأجهزة المرتبطة بالحساب</h3>
      <div id="mpnpDevices" class="mpnp-status">جارٍ تحميل الأجهزة…</div>
    </section>`;
  document.body.appendChild(overlay);
  const toast=document.createElement("div");toast.id="mpNotifyToast";toast.setAttribute("role","status");toast.setAttribute("aria-live","polite");document.body.appendChild(toast);
  const $=id=>document.getElementById(id);
  let profile=null,preferences=null,channel=null,audioContext=null,toastTimer=null;
  const fields={in_app_enabled:"mpnpInApp",sound_enabled:"mpnpSound",appointment_updates:"mpnpAppointments",prescription_updates:"mpnpPrescriptions",pharmacy_updates:"mpnpPharmacy",delivery_updates:"mpnpDelivery",account_security_updates:"mpnpSecurity",system_announcements:"mpnpSystem",marketing_updates:"mpnpMarketing",quiet_hours_enabled:"mpnpQuiet"};
  function status(message,error=false){$("mpnpStatus").textContent=message;$("mpnpStatus").style.color=error?"#a33":"#526674"}
  function showToast(title,message){toast.textContent=title+(message?" — "+message:"");toast.style.display="block";clearTimeout(toastTimer);toastTimer=setTimeout(()=>toast.style.display="none",6500)}
  async function loadProfile(){
    const {data:{user},error}=await client.auth.getUser();if(error||!user)throw new Error("سجّل الدخول أولًا للوصول إلى إعدادات التنبيه.");
    const {data,error:profileError}=await client.from("profiles").select("id,role,is_active").eq("user_id",user.id).maybeSingle();
    if(profileError)throw profileError;if(!data||!data.is_active)throw new Error("الحساب غير نشط أو لا يملك ملفًا صالحًا.");profile=data;
  }
  async function loadPreferences(){
    let {data,error}=await client.from("notification_preferences").select("*").eq("profile_id",profile.id).maybeSingle();
    if(error)throw error;
    if(!data){
      const {data:created,error:createError}=await client.from("notification_preferences").insert({profile_id:profile.id}).select("*").single();
      if(createError)throw createError;data=created;
    }
    preferences=data;
    Object.entries(fields).forEach(([key,id])=>$(id).checked=!!data[key]);
    $("mpnpQuietStart").value=String(data.quiet_hours_start||"22:00").slice(0,5);
    $("mpnpQuietEnd").value=String(data.quiet_hours_end||"08:00").slice(0,5);
  }
  async function loadDevices(){
    const {data,error}=await client.from("notification_devices").select("id,provider,platform,device_label,is_active,last_seen_at").eq("profile_id",profile.id).order("last_seen_at",{ascending:false});
    const box=$("mpnpDevices");box.innerHTML="";
    if(error){box.textContent="تعذر تحميل الأجهزة: "+error.message;return}
    if(!data?.length){box.textContent="لا توجد أجهزة مسجلة حتى الآن. سيتم تسجيل الجهاز بعد تهيئة خدمة Push.";return}
    data.forEach(device=>{
      const row=document.createElement("div");row.className="mpnp-device";
      const label=document.createElement("span");label.textContent=(device.device_label||device.platform)+" · "+device.provider+" · "+(device.is_active?"نشط":"متوقف");
      const revoke=document.createElement("button");revoke.className="mpnp-btn";revoke.type="button";revoke.textContent=device.is_active?"إيقاف الجهاز":"متوقف";
      revoke.disabled=!device.is_active;revoke.addEventListener("click",async()=>{const {error:updateError}=await client.from("notification_devices").update({is_active:false,updated_at:new Date().toISOString()}).eq("id",device.id);if(updateError){status("تعذر إيقاف الجهاز: "+updateError.message,true);return}await loadDevices()});
      row.append(label,revoke);box.appendChild(row);
    });
  }
  async function savePreferences(){
    const patch={profile_id:profile.id,updated_at:new Date().toISOString(),quiet_hours_start:$("mpnpQuietStart").value||"22:00",quiet_hours_end:$("mpnpQuietEnd").value||"08:00"};
    Object.entries(fields).forEach(([key,id])=>patch[key]=$(id).checked);
    const {data,error}=await client.from("notification_preferences").upsert(patch,{onConflict:"profile_id"}).select("*").single();
    if(error)throw error;preferences=data;status("تم حفظ تفضيلات الإشعارات لحسابك.");
  }
  function isQuietHours(){
    if(!preferences?.quiet_hours_enabled)return false;
    try{
      const parts=new Intl.DateTimeFormat("en-GB",{timeZone:preferences.timezone||"Africa/Cairo",hour:"2-digit",minute:"2-digit",hourCycle:"h23"}).formatToParts(new Date());
      const part=name=>Number(parts.find(x=>x.type===name)?.value||0);
      const now=part("hour")*60+part("minute");
      const toMinutes=value=>{const [h,m]=String(value||"00:00").slice(0,5).split(":").map(Number);return h*60+m};
      const start=toMinutes(preferences.quiet_hours_start),end=toMinutes(preferences.quiet_hours_end);
      return start===end?true:(start<end?(now>=start&&now<end):(now>=start||now<end));
    }catch(_){return false}
  }
  function allowsNotification(item){
    if(!preferences||!preferences.in_app_enabled)return false;
    const type=String(item.event_type||"").toLowerCase();
    let key=null;
    if(/appointment|booking|follow.?up/.test(type))key="appointment_updates";
    else if(/prescription|\brx\b/.test(type))key="prescription_updates";
    else if(/pharmacy|medicine|drug/.test(type))key="pharmacy_updates";
    else if(/delivery|courier/.test(type))key="delivery_updates";
    else if(/security|password|login/.test(type))key="account_security_updates";
    else if(/system_alert|announcement/.test(type))key="system_announcements";
    else if(/marketing|promotion/.test(type))key="marketing_updates";
    return !key||preferences[key]!==false;
  }
  function playForegroundTone(){
    if(!preferences?.sound_enabled||isQuietHours()||document.visibilityState!=="visible")return;
    try{
      const Audio=window.AudioContext||window.webkitAudioContext;if(!Audio)return;
      audioContext=audioContext||new Audio();if(audioContext.state==="suspended")audioContext.resume().catch(()=>{});
      [740,920].forEach((hz,i)=>{const osc=audioContext.createOscillator(),gain=audioContext.createGain(),start=audioContext.currentTime+i*.18;osc.frequency.value=hz;osc.connect(gain);gain.connect(audioContext.destination);gain.gain.setValueAtTime(.0001,start);gain.gain.exponentialRampToValueAtTime(.07,start+.02);gain.gain.exponentialRampToValueAtTime(.0001,start+.13);osc.start(start);osc.stop(start+.15)});
    }catch(_){}
  }
  function startRealtime(){
    if(channel||!profile)return;
    channel=client.channel("mawedak-notifications-"+profile.id)
      .on("postgres_changes",{event:"INSERT",schema:"public",table:"notifications",filter:"recipient_profile_id=eq."+profile.id},payload=>{
        const item=payload.new||{};if(!allowsNotification(item))return;
        showToast(item.title||"إشعار جديد",item.message||"");playForegroundTone();
        window.dispatchEvent(new CustomEvent("mawedak:notification",{detail:{id:item.id,event_type:item.event_type}}));
      })
      .on("postgres_changes",{event:"UPDATE",schema:"public",table:"notifications",filter:"recipient_profile_id=eq."+profile.id},payload=>{
        window.dispatchEvent(new CustomEvent("mawedak:notification-updated",{detail:{id:payload.new?.id}}));
      }).subscribe();
  }
  async function openPanel(){
    overlay.style.display="flex";
    try{const Audio=window.AudioContext||window.webkitAudioContext;if(Audio){audioContext=audioContext||new Audio();if(audioContext.state==="suspended")await audioContext.resume()}if(!profile)await loadProfile();await loadPreferences();await loadDevices();startRealtime();status("متصل بالتحديثات الفورية أثناء فتح هذه الصفحة.");}
    catch(error){status(error.message||"تعذر تحميل الإعدادات.",true)}
  }
  button.addEventListener("click",openPanel);
  $("mpnpClose").addEventListener("click",()=>overlay.style.display="none");
  overlay.addEventListener("click",event=>{if(event.target===overlay)overlay.style.display="none"});
  $("mpnpSave").addEventListener("click",async()=>{try{$("mpnpSave").disabled=true;status("جارٍ حفظ التفضيلات…");await savePreferences()}catch(error){status(error.message||"تعذر الحفظ.",true)}finally{$("mpnpSave").disabled=false}});
  async function bootRealtime(){
    try{if(!profile)await loadProfile();if(!preferences)await loadPreferences();startRealtime()}catch(_){}
  }
  client.auth.onAuthStateChange((event)=>{if(event==="SIGNED_OUT"){profile=null;preferences=null;if(channel){client.removeChannel(channel);channel=null}}else if(event==="SIGNED_IN"){profile=null;preferences=null;window.setTimeout(bootRealtime,0)}});
  client.auth.getSession().then(({data})=>{if(data?.session)bootRealtime()}).catch(()=>{});
  window.addEventListener("pagehide",()=>{if(channel)client.removeChannel(channel);if(audioContext)audioContext.close().catch(()=>{})});
})();

/* Load the explicit opt-in Web Push registration UI. */
(() => {
  const script = document.createElement("script");
  script.src = "/prototype/shared/notification-push.js";
  script.defer = true;
  document.head.appendChild(script);
})();

