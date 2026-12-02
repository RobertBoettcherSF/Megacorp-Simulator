--  SPDX-License-Identifier: MIT
--  Copyright (c) 2026 Robert Boettcher

with Interfaces;

--  Optional owner-supplied install. The host passes a path index.
--  Names and sizes only: this package does not read file bytes.
--  The marker table is the whole expected-name list.
package Megacorp.Syndicate is
   type Byte is new Interfaces.Unsigned_8;
   type Bytes is array (Natural range <>) of Byte;

   type Verdict is (Not_Syndicate, Base_1993, Plus, Revolt);

   type Report is record
      Kind       : Verdict := Not_Syndicate;
      Files      : Natural := 0;
      Intro_Size : Natural := 0;
      Has_Data   : Boolean := False;
      Has_Disk   : Boolean := False;
      Has_Save2  : Boolean := False;
   end record;

   --  Source is a little-endian index:
   --    u16 count, then count times
   --    u8 name length, name bytes, u32 size.
   --  Names may use either slash. Matching ignores case.
   function Classify (Source : Bytes) return Report
     with Post =>
       (if Classify'Result.Has_Data
          and then Classify'Result.Has_Disk
        then Classify'Result.Kind = Plus);
end Megacorp.Syndicate;
