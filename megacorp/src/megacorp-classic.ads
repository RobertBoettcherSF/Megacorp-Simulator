--  SPDX-License-Identifier: MIT
--  Copyright (c) 2026 Robert Boettcher

with Interfaces;

--  Optional owner-supplied classic data. The host passes a path
--  index. Names and sizes only: this package does not read file
--  bytes. The marker table in the body is the whole name list.
package Megacorp.Classic is
   type Byte is new Interfaces.Unsigned_8;
   type Bytes is array (Natural range <>) of Byte;

   type Verdict is (Not_Recognised, Base_Only, Full_Set, Extra);

   type Report is record
      Kind      : Verdict := Not_Recognised;
      Files     : Natural := 0;
      Exe_Size  : Natural := 0;
      Has_Base  : Boolean := False;
      Has_Extra : Boolean := False;
   end record;

   --  Source is a little-endian index:
   --    u16 count, then count times
   --    u8 name length, name bytes, u32 size.
   --  Names may use either slash. Matching ignores case.
   --  A repeated sound-card tree is ignored. One extra parent
   --  folder is allowed.
   function Classify (Source : Bytes) return Report
     with Post =>
       (if Classify'Result.Has_Base
          and then Classify'Result.Has_Extra
        then Classify'Result.Kind = Full_Set)
       and then
       (if Classify'Result.Has_Base
          and then not Classify'Result.Has_Extra
        then Classify'Result.Kind = Base_Only);

   --  0 when the built-in layout checks pass. A positive code
   --  names the check that failed.
   function Self_Check return Natural
     with Post => Self_Check'Result <= 9;
end Megacorp.Classic;
