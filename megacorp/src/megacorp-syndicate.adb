--  SPDX-License-Identifier: MIT
--  Copyright (c) 2026 Robert Boettcher

package body Megacorp.Syndicate is
   use type Interfaces.Unsigned_32;

   --  Adjust this table when a real install uses different names.
   --  data     directory component. 1993 base. Also matches
   --           SYNDICAT/DATA and one parent folder around it.
   --  datadisk directory component. With data, Syndicate Plus.
   --  save2    directory component. American Revolt saves.
   --  intro.exe  file name. Size is recorded. Not enough alone.
   Name_W : constant := 12;

   type Role is (Data_Dir, Disk_Dir, Save2_Dir, Intro_File);

   type Marker is record
      Kind : Role;
      Len  : Positive range 1 .. Name_W;
      Name : String (1 .. Name_W);
   end record;

   Markers : constant array (1 .. 4) of Marker :=
     ((Data_Dir, 4, "data        "),
      (Disk_Dir, 8, "datadisk    "),
      (Save2_Dir, 5, "save2       "),
      (Intro_File, 9, "intro.exe   "));

   procedure Note
     (Part : String;
      Size : Natural;
      Item : in out Report;
      Last : Boolean);
   procedure Scan
     (Path : String;
      Size : Natural;
      Item : in out Report);
   function Decide (Item : Report) return Verdict;
   function U16 (Source : Bytes; From : Natural) return Natural;
   function U32 (Source : Bytes; From : Natural) return Natural;

   procedure Fold (Text : in out String);

   procedure Fold (Text : in out String) is
   begin
      for I in Text'Range loop
         if Text (I) in 'A' .. 'Z' then
            Text (I) := Character'Val
              (Character'Pos (Text (I)) - Character'Pos ('A')
               + Character'Pos ('a'));
         end if;
      end loop;
   end Fold;

   procedure Note
     (Part : String;
      Size : Natural;
      Item : in out Report;
      Last : Boolean) is
      Slice : String (1 .. Name_W) := (others => ' ');
   begin
      if Part'Length = 0 or else Part'Length > Name_W then
         return;
      end if;
      Slice (1 .. Part'Length) := Part;
      Fold (Slice);
      for M of Markers loop
         if Part'Length = M.Len
           and then Slice (1 .. M.Len) = M.Name (1 .. M.Len)
         then
            case M.Kind is
               when Data_Dir =>
                  Item.Has_Data := True;
               when Disk_Dir =>
                  Item.Has_Disk := True;
               when Save2_Dir =>
                  Item.Has_Save2 := True;
               when Intro_File =>
                  if Last and then Item.Intro_Size = 0 then
                     Item.Intro_Size := Size;
                  end if;
            end case;
         end if;
      end loop;
   end Note;

   procedure Scan
     (Path : String;
      Size : Natural;
      Item : in out Report) is
      Start : Integer := Path'First;
      Stop : Integer;
   begin
      for I in Path'Range loop
         if Path (I) = '/' or else Path (I) = '\'
           or else I = Path'Last
         then
            if Path (I) = '/' or else Path (I) = '\' then
               Stop := I - 1;
            else
               Stop := I;
            end if;
            if Stop >= Start then
               Note
                 (Path (Start .. Stop), Size, Item,
                  Last => I = Path'Last
                    and then Path (I) /= '/'
                    and then Path (I) /= '\');
            end if;
            Start := I + 1;
         end if;
      end loop;
   end Scan;

   function Decide (Item : Report) return Verdict is
   begin
      if Item.Has_Data and then Item.Has_Disk then
         return Plus;
      elsif Item.Has_Data and then Item.Has_Save2 then
         return Revolt;
      elsif Item.Has_Data then
         return Base_1993;
      elsif Item.Has_Disk or else Item.Has_Save2 then
         return Revolt;
      else
         return Not_Syndicate;
      end if;
   end Decide;

   function U16 (Source : Bytes; From : Natural) return Natural is
   begin
      return Natural (Source (From))
        + Natural (Source (From + 1)) * 256;
   end U16;

   function U32 (Source : Bytes; From : Natural) return Natural is
      Value : Interfaces.Unsigned_32;
   begin
      Value := Interfaces.Unsigned_32 (Source (From))
        + Interfaces.Unsigned_32 (Source (From + 1)) * 256
        + Interfaces.Unsigned_32 (Source (From + 2)) * 65_536
        + Interfaces.Unsigned_32 (Source (From + 3)) * 16#0100_0000#;
      if Value > Interfaces.Unsigned_32 (Natural'Last) then
         return Natural'Last;
      end if;
      return Natural (Value);
   end U32;

   function Classify (Source : Bytes) return Report is
      Item : Report;
      Count : Natural;
      From : Natural;
      Len : Natural;
      Size : Natural;
      Path : String (1 .. 80);
   begin
      if Source'Length < 2 then
         return Item;
      end if;
      Count := U16 (Source, Source'First);
      From := Source'First + 2;
      while Item.Files < Count loop
         if From > Source'Last then
            exit;
         end if;
         Len := Natural (Source (From));
         From := From + 1;
         if Len = 0 or else Len > Path'Length
           or else From + Len + 4 - 1 > Source'Last
         then
            exit;
         end if;
         for I in 1 .. Len loop
            Path (I) := Character'Val (Source (From));
            From := From + 1;
         end loop;
         Size := U32 (Source, From);
         From := From + 4;
         Scan (Path (1 .. Len), Size, Item);
         Item.Files := Item.Files + 1;
      end loop;
      Item.Kind := Decide (Item);
      return Item;
   end Classify;
end Megacorp.Syndicate;
