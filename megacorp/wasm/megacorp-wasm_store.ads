--  SPDX-License-Identifier: MIT
--  Copyright (c) 2026 Robert Boettcher

with Interfaces;
with System;

--  Item 21. The browser calls these. They read and write the
--  version-2 snapshot and the delta log through the host files.
package Megacorp.Wasm_Store is
   procedure Boot (Seed : Interfaces.Unsigned_32)
     with Export,
          Convention => C,
          External_Name => "megacorp_boot";

   procedure Advance (Days : Interfaces.Unsigned_32)
     with Export,
          Convention => C,
          External_Name => "megacorp_advance";

   procedure Reset (Seed : Interfaces.Unsigned_32)
     with Export,
          Convention => C,
          External_Name => "megacorp_reset";

   function Import_Buffer return System.Address
     with Export,
          Convention => C,
          External_Name => "megacorp_import_buffer";

   function Import_Capacity return Interfaces.Unsigned_32
     with Export,
          Convention => C,
          External_Name => "megacorp_import_capacity";

   function Commit_Asset
     (Name : System.Address;
      Name_Len : Interfaces.Unsigned_32;
      Data_Len : Interfaces.Unsigned_32) return Interfaces.Unsigned_32
     with Export,
          Convention => C,
          External_Name => "megacorp_commit_asset";

   --  Item 22. One city command, then a batch of fixed ticks.
   procedure Command (Code, A, B, C, D, E : Integer)
     with Export,
          Convention => C,
          External_Name => "megacorp_command";

   procedure Play_Ticks (Count : Interfaces.Unsigned_32)
     with Export,
          Convention => C,
          External_Name => "megacorp_play";

   function City_State return System.Address
     with Export,
          Convention => C,
          External_Name => "megacorp_city";

   function City_State_Size return Interfaces.Unsigned_32
     with Export,
          Convention => C,
          External_Name => "megacorp_city_size";

   function Brief return System.Address
     with Export,
          Convention => C,
          External_Name => "megacorp_brief";

   function Brief_Size return Interfaces.Unsigned_32
     with Export,
          Convention => C,
          External_Name => "megacorp_brief_size";

   --  Item 25. Roster, research, and the player's funds.
   --  JavaScript only reads this buffer.
   function Office return System.Address
     with Export,
          Convention => C,
          External_Name => "megacorp_office";

   function Office_Size return Interfaces.Unsigned_32
     with Export,
          Convention => C,
          External_Name => "megacorp_office_size";

   --  Item 26. The current menu. JavaScript only draws it.
   function Menu_State return System.Address
     with Export,
          Convention => C,
          External_Name => "megacorp_menu";

   function Menu_State_Size return Interfaces.Unsigned_32
     with Export,
          Convention => C,
          External_Name => "megacorp_menu_size";

   --  Item 27. Event codes for the ticks just run, plus the
   --  voice and ambient tables.
   function Sound_State return System.Address
     with Export,
          Convention => C,
          External_Name => "megacorp_sound";

   function Sound_State_Size return Interfaces.Unsigned_32
     with Export,
          Convention => C,
          External_Name => "megacorp_sound_size";

   --  Classic data. The host writes a path index into this buffer.
   --  Names and sizes only. No file bytes cross this way.
   function Classic_Buffer return System.Address
     with Export,
          Convention => C,
          External_Name => "megacorp_classic_buffer";

   function Classic_Capacity return Interfaces.Unsigned_32
     with Export,
          Convention => C,
          External_Name => "megacorp_classic_capacity";

   function Classic_Commit
     (Length : Interfaces.Unsigned_32) return Interfaces.Unsigned_32
     with Export,
          Convention => C,
          External_Name => "megacorp_classic_commit";

   function Classic_Field (Index : Interfaces.Unsigned_32) return Integer
     with Export,
          Convention => C,
          External_Name => "megacorp_classic_field";

   --  Version 0.30. The live world digest, 16 hex digits.
   function World_Digest return System.Address
     with Export,
          Convention => C,
          External_Name => "megacorp_digest";

   function World_Digest_Size return Interfaces.Unsigned_32
     with Export,
          Convention => C,
          External_Name => "megacorp_digest_size";

   function Act_Count return Interfaces.Unsigned_32
     with Export,
          Convention => C,
          External_Name => "megacorp_act_count";

   function Act_Dropped return Interfaces.Unsigned_32
     with Export,
          Convention => C,
          External_Name => "megacorp_act_dropped";

   function Act_Field
     (Index : Interfaces.Unsigned_32;
      Field : Interfaces.Unsigned_32) return Integer
     with Export,
          Convention => C,
          External_Name => "megacorp_act_field";
end Megacorp.Wasm_Store;
