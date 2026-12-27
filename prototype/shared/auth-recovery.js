(()=>{
  const passwordField=document.querySelector('input[type="password"]');
  if(!passwordField||typeof sb==="undefined"||!sb?.auth)return;
  const host=passwordField.closest("form")||passwordField.parentElement;
  if(!host||host.querySelector("[data-password-recovery]"))return;
  const wrap=document.createElement("div");
  wrap.dataset.passwordRecovery="true";
  wrap.style.cssText="margin-top:10px;display:flex;gap:8px;align-items:center;flex-wrap:wrap";
  const button=document.createElement("button");
  button.type="button";button.textContent="نسيت كلمة المرور؟";
  button.style.cssText="border:0;background:transparent;color:#087f83;text-decoration:underline;padding:7px 0;font:inherit;cursor:pointer";
  const status=document.createElement("span");status.setAttribute("role","status");status.setAttribute("aria-live","polite");status.style.cssText="font-size:12px;color:#526477";
  button.addEventListener("click",async()=>{
    const emailInput=(host.querySelector('input[type="email"]'))||document.querySelector('input[type="email"]');
    const email=String(emailInput?.value??"").normalize("NFKC").replace(/[\u200B-\u200F\u202A-\u202E\u2060\uFEFF]/g,"").trim().toLowerCase();
    if(!email){status.textContent="اكتب بريدك الإلكتروني أولًا.";emailInput?.focus();return;}
    button.disabled=true;status.textContent="جارٍ إرسال رابط الاستعادة…";
    try{
      const redirectTo=location.origin+"/prototype/auth/recovery.html";
      const {error}=await sb.auth.resetPasswordForEmail(email,{redirectTo});
      if(error)throw error;
      status.textContent="لو البريد مسجل، هيوصلك رابط آمن لاستعادة كلمة المرور. راجع الوارد والرسائل غير المرغوبة.";
    }catch(error){status.textContent=error?.message||"تعذر إرسال رابط الاستعادة. حاول مرة أخرى.";}
    finally{button.disabled=false;}
  });
  wrap.append(button,status);host.appendChild(wrap);
})();
