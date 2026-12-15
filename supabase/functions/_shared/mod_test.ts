import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { hmacHex, timingSafeEqual } from "./mod.ts";

Deno.test("hmac is deterministic", async () => {
  assertEquals(await hmacHex("s", "m"), await hmacHex("s", "m"));
});
Deno.test("timingSafeEqual", () => {
  assertEquals(timingSafeEqual("abc", "abc"), true);
  assertEquals(timingSafeEqual("abc", "abd"), false);
  assertEquals(timingSafeEqual("abc", "ab"), false);
});
