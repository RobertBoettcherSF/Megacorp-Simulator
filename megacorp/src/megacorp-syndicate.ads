--  SPDX-License-Identifier: MIT
--  Copyright (c) 2026 Robert Boettcher

with Interfaces;

--  Optional owner-supplied install. The host passes a path index.
--  Names and sizes only: this package does not read file bytes.
--  The marker table in the body is the whole expected-name list.
package Megacorp.Syndicate is
   type Byte is new Interfaces.Unsigned_8;
   type Bytes is array (Natural range <>) of Byte;

   type Verdict is (Not_Syndicate, Base_1993, Plus, Revolt);

   type Report is record
      Kind      : Verdict := Not_Syndicate;
      Files     : Natural := 0;
      Exe_Size  : Natural := 0;
      Has_Base  : Boolean := False;
      Has_Revolt : Boolean := False;
   end record;

   --  Source is a little-endian index:
   --    u16 count, then count times
   --    u8 name length, name bytes, u32 size.
   --  Names may use either slash. Matching ignores case.
   --  A path under SB16 is ignored. The wrapper folder may be
   --  absent, or one level above SYNDICAT and DATADISK.
   function Classify (Source : Bytes) return Report
     with Post =>
       (if Classify'Result.Has_Base
          and then Classify'Result.Has_Revolt
        then Classify'Result.Kind = Plus)
       and then
       (if Classify'Result.Has_Base
          and then not Classify'Result.Has_Revolt
        then Classify'Result.Kind = Base_1993);
end Megacorp.Syndicate;
