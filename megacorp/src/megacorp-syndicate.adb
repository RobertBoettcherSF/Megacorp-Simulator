--  SPDX-License-Identifier: MIT
--  Copyright (c) 2026 Robert Boettcher

package body Megacorp.Syndicate is
   use type Interfaces.Unsigned_32;

   --  Names from a real Syndicate Plus tree (2 Dec 2026).
   --  Structure only. No original bytes.
   --  Syndicat/ holds SYND.EXE, DOS4GW.EXE, INSTALLA.EXE.
   --  DATA/ is the small shell set (font, language, title).
   --  SYNDICAT/DATA/ is the base game.
   --  DATADISK/DATA/ is American Revolt.
   --  SB16/ repeats those trees for Sound Blaster 16 and is ignored.
   --  SYND/SAVE and SYND/SAVE2 are save folders. DOCS/ is documents.
   Name_W : constant := 16;
   Max_Part : constant := 12;

   type Role is
     (Part_Syndicat, Part_Datadisk, Part_Data, Part_Sb16,
      Part_Save, Part_Save2,
      Root_Exe, Shell_File, Bare_File, Pref_Hspr,
      Pref_Miss, Pref_Game, Pref_Map, Suff_Ani);

   type Marker is record
      Kind : Role;
      Len  : Natural range 0 .. Name_W;
      Name : String (1 .. Name_W);
   end record;

   function Box (Text : String) return String;
   function Row (Kind : Role; Text : String) return Marker;

   function Box (Text : String) return String is
      Slot : String (1 .. Name_W) := (others => ' ');
   begin
      Slot (1 .. Text'Length) := Text;
      return Slot;
   end Box;

   function Row (Kind : Role; Text : String) return Marker is
   begin
      return (Kind, Text'Length, Box (Text));
   end Row;

   Markers : constant array (Positive range <>) of Marker :=
     (Row (Part_Syndicat, "syndicat"),
      Row (Part_Datadisk, "datadisk"),
      Row (Part_Data, "data"),
      Row (Part_Sb16, "sb16"),
      Row (Part_Save, "save"),
      Row (Part_Save2, "save2"),
      Row (Root_Exe, "synd.exe"),
      Row (Root_Exe, "dos4gw.exe"),
      Row (Root_Exe, "installa.exe"),
      Row (Shell_File, "font.dat"),
      Row (Shell_File, "font.tab"),
      Row (Shell_File, "language.dat"),
      Row (Shell_File, "light.dat"),
      Row (Shell_File, "main.dat"),
      Row (Shell_File, "mains.dat"),
      Row (Shell_File, "select.dat"),
      Row (Shell_File, "soundc.dat"),
      Row (Shell_File, "soundio.dat"),
      Row (Shell_File, "soundof.dat"),
      Row (Shell_File, "title.dat"),
      Row (Bare_File, "col01.dat"),
      Row (Bare_File, "hblk01.dat"),
      Row (Bare_File, "hpalette.dat"),
      Row (Shell_File, "hpal01.dat"),
      Row (Shell_File, "hpal02.dat"),
      Row (Shell_File, "hpal03.dat"),
      Row (Shell_File, "hpal04.dat"),
      Row (Shell_File, "hpal05.dat"),
      Row (Bare_File, "hspr-0-d.dat"),
      Row (Bare_File, "hspr-0-d.tab"),
      Row (Bare_File, "hspr-1-d.dat"),
      Row (Bare_File, "hspr-1-d.tab"),
      Row (Shell_File, "gsound-0.dat"),
      Row (Shell_File, "gsound-0.tab"),
      Row (Shell_File, "isnds-0.dat"),
      Row (Shell_File, "isnds-0.tab"),
      Row (Shell_File, "isnds-1.dat"),
      Row (Shell_File, "isnds-1.tab"),
      Row (Pref_Hspr, "hspr"),
      Row (Pref_Miss, "miss"),
      Row (Pref_Game, "game"),
      Row (Pref_Map, "map"),
      Row (Suff_Ani, ".ani"));

   type Piece is record
      Len  : Natural := 0;
      Text : String (1 .. Name_W) := (others => ' ');
   end record;

   type Pieces is array (1 .. Max_Part) of Piece;

   procedure Fold (Text : in out String);
   function Same (Item : Piece; Kind : Role) return Boolean;
   function Exact (Text : String; Kind : Role) return Boolean;
   function Prefixed (Text : String; Kind : Role) return Boolean;
   function Suffixed (Text : String; Kind : Role) return Boolean;
   function Numbered
     (Text : String;
      Kind : Role) return Boolean;
   function Bare_Base (Text : String) return Boolean;
   procedure Consider
     (Path : String;
      Size : Natural;
      Item : in out Report);
   function Decide (Item : Report) return Verdict;
   function U16 (Source : Bytes; From : Natural) return Natural;
   function U32 (Source : Bytes; From : Natural) return Natural;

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

   function Same (Item : Piece; Kind : Role) return Boolean is
   begin
      for M of Markers loop
         if M.Kind = Kind
           and then Item.Len = M.Len
           and then Item.Text (1 .. M.Len) = M.Name (1 .. M.Len)
         then
            return True;
         end if;
      end loop;
      return False;
   end Same;

   function Exact (Text : String; Kind : Role) return Boolean is
   begin
      for M of Markers loop
         if M.Kind = Kind
           and then Text'Length = M.Len
           and then Text = M.Name (1 .. M.Len)
         then
            return True;
         end if;
      end loop;
      return False;
   end Exact;

   function Prefixed (Text : String; Kind : Role) return Boolean is
   begin
      for M of Markers loop
         if M.Kind = Kind
           and then Text'Length >= M.Len
           and then Text (Text'First .. Text'First + M.Len - 1)
             = M.Name (1 .. M.Len)
         then
            return True;
         end if;
      end loop;
      return False;
   end Prefixed;

   function Suffixed (Text : String; Kind : Role) return Boolean is
   begin
      for M of Markers loop
         if M.Kind = Kind
           and then Text'Length >= M.Len
           and then Text (Text'Last - M.Len + 1 .. Text'Last)
             = M.Name (1 .. M.Len)
         then
            return True;
         end if;
      end loop;
      return False;
   end Suffixed;

   function Numbered
     (Text : String;
      Kind : Role) return Boolean is
   begin
      for M of Markers loop
         if M.Kind = Kind
           and then Text'Length > M.Len + 4
           and then Text (Text'First .. Text'First + M.Len - 1)
             = M.Name (1 .. M.Len)
           and then Text (Text'Last - 3 .. Text'Last) = ".dat"
         then
            declare
               Digits_Ok : Boolean := True;
            begin
               for I in Text'First + M.Len .. Text'Last - 4 loop
                  if Text (I) not in '0' .. '9' then
                     Digits_Ok := False;
                  end if;
               end loop;
               if Digits_Ok then
                  return True;
               end if;
            end;
         end if;
      end loop;
      return False;
   end Numbered;

   function Bare_Base (Text : String) return Boolean is
   begin
      return Exact (Text, Bare_File)
        or else Prefixed (Text, Pref_Hspr);
   end Bare_Base;

   procedure Consider
     (Path : String;
      Size : Natural;
      Item : in out Report) is
      Part : Pieces;
      N : Natural := 0;
      Start : Integer := Path'First;
      Stop : Integer;
      File_Name : Piece;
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
            if Stop >= Start and then Stop - Start < Name_W then
               if N = Max_Part then
                  for J in 1 .. Max_Part - 1 loop
                     Part (J) := Part (J + 1);
                  end loop;
                  N := Max_Part - 1;
               end if;
               N := N + 1;
               Part (N).Len := Stop - Start + 1;
               Part (N).Text (1 .. Part (N).Len) :=
                 Path (Start .. Stop);
               Fold (Part (N).Text (1 .. Part (N).Len));
            end if;
            Start := I + 1;
         end if;
      end loop;
      for I in 1 .. N loop
         if Same (Part (I), Part_Sb16) then
            return;
         end if;
      end loop;
      for I in 1 .. N - 1 loop
         if Same (Part (I), Part_Syndicat)
           and then Same (Part (I + 1), Part_Data)
         then
            --  Syndicat/DATA is the small shell set. SYNDICAT/DATA
            --  is the base game: either nested under that wrapper
            --  (two syndicat components) or holding a non-shell file.
            if I > 1 and then Same (Part (I - 1), Part_Syndicat) then
               Item.Has_Base := True;
            elsif I + 2 = N
              and then not Exact
                (Part (N).Text (1 .. Part (N).Len), Shell_File)
            then
               Item.Has_Base := True;
            elsif I + 2 < N then
               Item.Has_Base := True;
            end if;
         end if;
         if Same (Part (I), Part_Datadisk)
           and then Same (Part (I + 1), Part_Data)
         then
            Item.Has_Revolt := True;
         end if;
      end loop;
      if N = 0 then
         return;
      end if;
      File_Name := Part (N);
      if Exact (File_Name.Text (1 .. File_Name.Len), Root_Exe)
        and then File_Name.Text (1 .. File_Name.Len) = "synd.exe"
        and then Item.Exe_Size = 0
      then
         Item.Exe_Size := Size;
      end if;
      if N >= 2
        and then Same (Part (N - 1), Part_Data)
        and then (N = 2
          or else (not Same (Part (N - 2), Part_Syndicat)
            and then not Same (Part (N - 2), Part_Datadisk)))
        and then Bare_Base (File_Name.Text (1 .. File_Name.Len))
      then
         Item.Has_Base := True;
      end if;
      --  The remaining rows (shell files, palettes, missions,
      --  maps, games, animation) are the name list. Matching
      --  them does not change the verdict on its own.
      if Exact (File_Name.Text (1 .. File_Name.Len), Shell_File)
        or else Numbered (File_Name.Text (1 .. File_Name.Len),
          Pref_Miss)
        or else Numbered (File_Name.Text (1 .. File_Name.Len),
          Pref_Game)
        or else Numbered (File_Name.Text (1 .. File_Name.Len),
          Pref_Map)
        or else Suffixed (File_Name.Text (1 .. File_Name.Len),
          Suff_Ani)
      then
         null;
      end if;
   end Consider;

   function Decide (Item : Report) return Verdict is
   begin
      if Item.Has_Base and then Item.Has_Revolt then
         return Plus;
      elsif Item.Has_Base then
         return Base_1993;
      elsif Item.Has_Revolt then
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
         Consider (Path (1 .. Len), Size, Item);
         Item.Files := Item.Files + 1;
      end loop;
      Item.Kind := Decide (Item);
      return Item;
   end Classify;
end Megacorp.Syndicate;
