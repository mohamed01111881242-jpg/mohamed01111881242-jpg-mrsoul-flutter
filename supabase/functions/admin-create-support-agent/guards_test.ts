import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { extractBearerToken, isActiveAdmin, validateSupportAgentInput } from "./guards.ts";
Deno.test("Bearer parsing", () => {
  assertEquals(extractBearerToken("Bearer abc"), "abc");
  assertEquals(extractBearerToken("bearer abc"), "abc");
  assertEquals(extractBearerToken(null), null);
  assertEquals(extractBearerToken("Basic abc"), null);
  assertEquals(extractBearerToken("Bearer   "), null);
});
Deno.test("support-agent input validation and normalization", () => {
  assertEquals(validateSupportAgentInput({full_name:" Agent ",email:" A@EXAMPLE.COM ",phone:" 01012345678 "}), {full_name:"Agent",email:"a@example.com",phone:"01012345678"});
  assertEquals(validateSupportAgentInput({full_name:"A",email:"a@example.com",phone:"01012345678"}), null);
  assertEquals(validateSupportAgentInput({full_name:"Agent",email:"bad",phone:"01012345678"}), null);
  assertEquals(validateSupportAgentInput({full_name:"Agent",email:"a@example.com",phone:"123"}), null);
});
Deno.test("admin guard requires active admin", () => {
  assertEquals(isActiveAdmin({role:"admin",is_active:true}), true);
  assertEquals(isActiveAdmin({role:"admin",is_active:false}), false);
  assertEquals(isActiveAdmin({role:"support_agent",is_active:true}), false);
  assertEquals(isActiveAdmin(null), false);
});
