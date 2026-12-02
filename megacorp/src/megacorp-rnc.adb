--  SPDX-License-Identifier: MIT
--  Copyright (c) 2026 Robert Boettcher

package body Megacorp.RNC is
   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_32;

   subtype U16 is Interfaces.Unsigned_16;
   subtype U32 is Interfaces.Unsigned_32;

   type Reader is record
      Pos  : Natural := 0;
      Buf  : U16 := 0;
      Left : Natural := 0;
      Bad  : Boolean := False;
   end record;

   type Writer is record
      Pos    : Natural := 0;
      Word   : Natural := 0;
      Acc    : U16 := 0;
      Filled : Natural := 0;
      Left   : Natural := 0;
      Bad    : Boolean := False;
   end record;

   type Lengths is array (0 .. 15) of Natural;
   type Codes is array (0 .. 15) of Natural;

   type Table is record
      Count : Natural := 0;
      Len   : Lengths := (others => 0);
      Code  : Codes := (others => 0);
   end record;

   function Bit_Length (Value : Natural) return Natural;
   function Crc16 (Item : Bytes) return U16;
   function Be32
     (Source : Bytes;
      From : Natural) return U32;
   function Be16
     (Source : Bytes;
      From : Natural) return U16;
   procedure Put_Be32
     (Dest : in out Bytes;
      From : Natural;
      Value : U32);
   procedure Put_Be16
     (Dest : in out Bytes;
      From : Natural;
      Value : U16);
   function Get_Bits
     (Source : Bytes;
      State : in out Reader;
      N : Natural) return Natural;
   function Get_Byte
     (Source : Bytes;
      State : in out Reader) return Byte;
   procedure Put_Bits
     (Dest : in out Bytes;
      State : in out Writer;
      Value : Natural;
      N : Natural);
   procedure Put_Byte
     (Dest : in out Bytes;
      State : in out Writer;
      Value : Byte);
   procedure Build (Item : in out Table);
   procedure Read_Table
     (Source : Bytes;
      State : in out Reader;
      Item : out Table);
   function Decode
     (Source : Bytes;
      State : in out Reader;
      Item : Table) return Natural;
   function Get_Value
     (Source : Bytes;
      State : in out Reader;
      Item : Table) return Natural;
   procedure Write_Table
     (Dest : in out Bytes;
      State : in out Writer;
      Item : Table);
   procedure Put_Value
     (Dest : in out Bytes;
      State : in out Writer;
      Item : Table;
      Value : Natural);
   function Words (Value : Natural) return Natural;
   procedure Literal_Table
     (Item : out Table;
      Symbols : Natural);
   function Payload
     (Source : Bytes;
      State : in out Reader;
      Dest : out Bytes;
      Need : Natural) return Status;

   function Bit_Length (Value : Natural) return Natural is
      N : Natural := 0;
      X : Natural := Value;
   begin
      while X > 0 loop
         X := X / 2;
         N := N + 1;
      end loop;
      return N;
   end Bit_Length;

   function Crc16 (Item : Bytes) return U16 is
      --  CRC-16/ARC: reflected polynomial 16#A001#, initial 0.
      --  The public header says CRC-16 and does not name the
      --  polynomial. This is the CRC-16 whose check value on
      --  "123456789" is 16#BB3D#.
         Sum : U16 := 0;
         Round : Natural;
   begin
      for B of Item loop
         Sum := Sum xor U16 (B);
         Round := 8;
         while Round > 0 loop
            if (Sum and 1) = 1 then
               Sum := (Sum / 2) xor 16#A001#;
            else
               Sum := Sum / 2;
            end if;
            Round := Round - 1;
         end loop;
      end loop;
      return Sum;
   end Crc16;

   function Be32
     (Source : Bytes;
      From : Natural) return U32 is
   begin
      return U32 (Source (From)) * 16#0100_0000#
        + U32 (Source (From + 1)) * 16#0001_0000#
        + U32 (Source (From + 2)) * 16#0000_0100#
        + U32 (Source (From + 3));
   end Be32;

   function Be16
     (Source : Bytes;
      From : Natural) return U16 is
   begin
      return U16 (Source (From)) * 256 + U16 (Source (From + 1));
   end Be16;

   procedure Put_Be32
     (Dest : in out Bytes;
      From : Natural;
      Value : U32) is
   begin
      Dest (From) := Byte (Value / 16#0100_0000#);
      Dest (From + 1) := Byte ((Value / 16#0001_0000#) mod 256);
      Dest (From + 2) := Byte ((Value / 16#0000_0100#) mod 256);
      Dest (From + 3) := Byte (Value mod 256);
   end Put_Be32;

   procedure Put_Be16
     (Dest : in out Bytes;
      From : Natural;
      Value : U16) is
   begin
      Dest (From) := Byte (Value / 256);
      Dest (From + 1) := Byte (Value mod 256);
   end Put_Be16;

   function Get_Bits
     (Source : Bytes;
      State : in out Reader;
      N : Natural) return Natural is
      Acc : Natural := 0;
   begin
      for I in 1 .. N loop
         if State.Bad then
            return 0;
         end if;
         if State.Left = 0 then
            if State.Pos + 1 > Source'Last then
               State.Bad := True;
               return 0;
            end if;
            State.Buf := U16 (Source (State.Pos)) * 256
              + U16 (Source (State.Pos + 1));
            State.Pos := State.Pos + 2;
            State.Left := 16;
         end if;
         Acc := Acc * 2;
         if State.Buf >= 16#8000# then
            Acc := Acc + 1;
         end if;
         State.Buf := State.Buf * 2;
         State.Left := State.Left - 1;
      end loop;
      return Acc;
   end Get_Bits;

   function Get_Byte
     (Source : Bytes;
      State : in out Reader) return Byte is
   begin
      if State.Pos > Source'Last then
         State.Bad := True;
         return 0;
      end if;
      State.Pos := State.Pos + 1;
      return Source (State.Pos - 1);
   end Get_Byte;

   procedure Put_Bits
     (Dest : in out Bytes;
      State : in out Writer;
      Value : Natural;
      N : Natural) is
      Bit : Natural;
   begin
      for I in reverse 0 .. N - 1 loop
         if State.Bad then
            return;
         end if;
         if State.Left = 0 then
            if State.Pos + 1 > Dest'Last then
               State.Bad := True;
               return;
            end if;
            State.Word := State.Pos;
            Dest (State.Word) := 0;
            Dest (State.Word + 1) := 0;
            State.Filled := 0;
            State.Acc := 0;
            State.Left := 16;
            State.Pos := State.Pos + 2;
         end if;
         Bit := (Value / (2 ** I)) mod 2;
         if Bit = 1 then
            State.Acc := State.Acc
              or Interfaces.Shift_Left
                (U16'(1), 15 - State.Filled);
         end if;
         State.Filled := State.Filled + 1;
         State.Left := State.Left - 1;
         Dest (State.Word) := Byte (State.Acc / 256);
         Dest (State.Word + 1) := Byte (State.Acc mod 256);
      end loop;
   end Put_Bits;

   procedure Put_Byte
     (Dest : in out Bytes;
      State : in out Writer;
      Value : Byte) is
   begin
      if State.Pos > Dest'Last then
         State.Bad := True;
         return;
      end if;
      Dest (State.Pos) := Value;
      State.Pos := State.Pos + 1;
   end Put_Byte;

   procedure Build (Item : in out Table) is
      Count : array (0 .. 16) of Natural := (others => 0);
      Next : array (1 .. 16) of Natural := (others => 0);
      Code : Natural := 0;
   begin
      for I in 0 .. Item.Count - 1 loop
         if Item.Len (I) > 0 then
            Count (Item.Len (I)) := Count (Item.Len (I)) + 1;
         end if;
      end loop;
      for Bits in 1 .. 16 loop
         Next (Bits) := Code;
         Code := (Code + Count (Bits)) * 2;
      end loop;
      for I in 0 .. Item.Count - 1 loop
         if Item.Len (I) > 0 then
            Item.Code (I) := Next (Item.Len (I));
            Next (Item.Len (I)) := Next (Item.Len (I)) + 1;
         end if;
      end loop;
   end Build;

   procedure Read_Table
     (Source : Bytes;
      State : in out Reader;
      Item : out Table) is
   begin
      Item.Count := Get_Bits (Source, State, 5);
      if Item.Count > 16 then
         State.Bad := True;
         Item.Count := 0;
         return;
      end if;
      for I in 0 .. Item.Count - 1 loop
         Item.Len (I) := Get_Bits (Source, State, 4);
         if Item.Len (I) > 16 then
            State.Bad := True;
            return;
         end if;
      end loop;
      Build (Item);
   end Read_Table;

   function Decode
     (Source : Bytes;
      State : in out Reader;
      Item : Table) return Natural is
      Acc : Natural := 0;
   begin
      if Item.Count = 0 or else State.Bad then
         return 0;
      end if;
      for Length in 1 .. 16 loop
         Acc := Acc * 2 + Get_Bits (Source, State, 1);
         if State.Bad then
            return 0;
         end if;
         for I in 0 .. Item.Count - 1 loop
            if Item.Len (I) = Length and then Item.Code (I) = Acc then
               return I;
            end if;
         end loop;
      end loop;
      State.Bad := True;
      return 0;
   end Decode;

   function Get_Value
     (Source : Bytes;
      State : in out Reader;
      Item : Table) return Natural is
      Sym : Natural;
   begin
      if Item.Count = 0 then
         return 0;
      end if;
      Sym := Decode (Source, State, Item);
      if Sym <= 1 or else State.Bad then
         return Sym;
      end if;
      return (2 ** (Sym - 1))
        + Get_Bits (Source, State, Sym - 1);
   end Get_Value;

   procedure Write_Table
     (Dest : in out Bytes;
      State : in out Writer;
      Item : Table) is
   begin
      Put_Bits (Dest, State, Item.Count, 5);
      for I in 0 .. Item.Count - 1 loop
         Put_Bits (Dest, State, Item.Len (I), 4);
      end loop;
   end Write_Table;

   procedure Put_Value
     (Dest : in out Bytes;
      State : in out Writer;
      Item : Table;
      Value : Natural) is
      Sym : Natural;
      Extra : Natural;
   begin
      if Value <= 1 then
         Sym := Value;
         Extra := 0;
      else
         Sym := Bit_Length (Value);
         Extra := Value - (2 ** (Sym - 1));
      end if;
      Put_Bits (Dest, State, Item.Code (Sym), Item.Len (Sym));
      if Sym > 1 then
         Put_Bits (Dest, State, Extra, Sym - 1);
      end if;
   end Put_Value;

   function Payload
     (Source : Bytes;
      State : in out Reader;
      Dest : out Bytes;
      Need : Natural) return Status is
      Lit : Table;
      Off : Table;
      Lns : Table;
      Blocks : Natural;
      Made : Natural := 0;
      Nlit : Natural;
      Offset : Natural;
      Length : Natural;
      Guard : Natural := 0;
   begin
      while Made < Need loop
         Guard := Guard + 1;
         if Guard > Need + 2 then
            return Bad_Size;
         end if;
         Read_Table (Source, State, Lit);
         Read_Table (Source, State, Off);
         Read_Table (Source, State, Lns);
         Blocks := Get_Bits (Source, State, 16);
         if State.Bad then
            return Truncated;
         end if;
         while Blocks > 0 loop
            Nlit := Get_Value (Source, State, Lit);
            if State.Bad or else Made + Nlit > Need then
               return (if State.Bad then Truncated else Bad_Size);
            end if;
            for I in 1 .. Nlit loop
               Dest (Dest'First + Made) := Get_Byte (Source, State);
               Made := Made + 1;
            end loop;
            if State.Bad then
               return Truncated;
            end if;
            Blocks := Blocks - 1;
            exit when Blocks = 0;
            Offset := Get_Value (Source, State, Off) + 1;
            Length := Get_Value (Source, State, Lns) + 2;
            if State.Bad then
               return Truncated;
            end if;
            if Offset < 1 or else Offset > Made
              or else Made + Length > Need
            then
               return Overrun;
            end if;
            for I in 1 .. Length loop
               Dest (Dest'First + Made) :=
                 Dest (Dest'First + Made - Offset);
               Made := Made + 1;
            end loop;
         end loop;
      end loop;
      if Need = 0 then
         Read_Table (Source, State, Lit);
         Read_Table (Source, State, Off);
         Read_Table (Source, State, Lns);
         Blocks := Get_Bits (Source, State, 16);
         if State.Bad or else Blocks /= 0 then
            return (if State.Bad then Truncated else Bad_Size);
         end if;
      end if;
      return Done;
   end Payload;

   function Words (Value : Natural) return Natural is
   begin
      return Bit_Length (Value) + 1;
   end Words;

   procedure Literal_Table
     (Item : out Table;
      Symbols : Natural) is
   begin
      Item.Count := Symbols;
      for I in 0 .. Symbols - 1 loop
         Item.Len (I) := 4;
      end loop;
      Build (Item);
   end Literal_Table;

   function Unpack
     (Source : Bytes;
      Count : Natural;
      Dest : out Bytes;
      Used : out Natural) return Status is
      First : constant Natural := Source'First;
      Last : Natural;
      Plain : U32;
      Packed : U32;
      Want_Plain : U16;
      Want_Packed : U16;
      Got : Status;
      State : Reader;
   begin
      Used := 0;
      if Count < 3 then
         if Count > Dest'Length then
            return Overrun;
         end if;
         Dest (Dest'First .. Dest'First + Count - 1) :=
           Source (First .. First + Count - 1);
         Used := Count;
         return Raw;
      end if;
      if Source (First) /= Byte (Character'Pos ('R'))
        or else Source (First + 1) /= Byte (Character'Pos ('N'))
        or else Source (First + 2) /= Byte (Character'Pos ('C'))
      then
         if Count > Dest'Length then
            return Overrun;
         end if;
         Dest (Dest'First .. Dest'First + Count - 1) :=
           Source (First .. First + Count - 1);
         Used := Count;
         return Raw;
      end if;
      if Count < 18 then
         return Bad_Header;
      end if;
      if Source (First + 3) /= 1 then
         return Bad_Method;
      end if;
      Plain := Be32 (Source, First + 4);
      Packed := Be32 (Source, First + 8);
      Want_Plain := Be16 (Source, First + 12);
      Want_Packed := Be16 (Source, First + 14);
      if Packed > U32 (Count - 18)
        or else Plain > U32 (Dest'Length)
        or else Plain > 1_048_576
      then
         return Overrun;
      end if;
      Last := First + 18 + Natural (Packed) - 1;
      if Crc16 (Source (First + 18 .. Last)) /= Want_Packed
        or else Natural (Packed) /= Count - 18
      then
         return Bad_Crc;
      end if;
      State.Pos := First + 18;
      Got := Payload
        (Source (First .. Last), State, Dest, Natural (Plain));
      if Got /= Done then
         return Got;
      end if;
      if Crc16 (Dest (Dest'First .. Dest'First + Natural (Plain) - 1))
        /= Want_Plain
      then
         return Bad_Crc;
      end if;
      Used := Natural (Plain);
      return Done;
   end Unpack;

   function Pack
     (Source : Bytes;
      Dest : out Bytes;
      Used : out Natural) return Status is
      Half : constant Natural := Source'Length / 2;
      Repeat : Boolean;
      Lit : Table;
      Off : Table;
      Lns : Table;
      State : Writer;
      Body_At : Natural;
      Sum_P : U16;
      Sum_U : U16;
      Chunk : Natural;
      Done_N : Natural := 0;
      Symbols : Natural;
   begin
      Used := 0;
      if Dest'Length < 18 then
         return Overrun;
      end if;
      Repeat := Source'Length >= 4
        and then Source'Length mod 2 = 0
        and then Half <= 4096
        and then Source (Source'First .. Source'First + Half - 1)
          = Source (Source'First + Half .. Source'Last);
      State.Pos := Dest'First + 18;
      if Repeat then
         Symbols := Words (Half);
         if Symbols > 16
           or else Words (Half - 1) > 16
           or else Words (Half - 2) > 16
         then
            Repeat := False;
         end if;
      end if;
      if Repeat then
         Literal_Table (Lit, Words (Half));
         Literal_Table (Off, Words (Half - 1));
         Literal_Table (Lns, Words (Half - 2));
         Write_Table (Dest, State, Lit);
         Write_Table (Dest, State, Off);
         Write_Table (Dest, State, Lns);
         Put_Bits (Dest, State, 2, 16);
         Put_Value (Dest, State, Lit, Half);
         for I in Source'First .. Source'First + Half - 1 loop
            Put_Byte (Dest, State, Source (I));
         end loop;
         Put_Value (Dest, State, Off, Half - 1);
         Put_Value (Dest, State, Lns, Half - 2);
         Put_Value (Dest, State, Lit, 0);
      else
         while Done_N < Source'Length loop
            Chunk := Source'Length - Done_N;
            if Chunk > 4096 then
               Chunk := 4096;
            end if;
            if Chunk = 1 then
               Symbols := 2;
            else
               Symbols := Words (Chunk);
            end if;
            if Symbols > 16 then
               return Overrun;
            end if;
            Literal_Table (Lit, Symbols);
            Off.Count := 0;
            Lns.Count := 0;
            Write_Table (Dest, State, Lit);
            Write_Table (Dest, State, Off);
            Write_Table (Dest, State, Lns);
            Put_Bits (Dest, State, 1, 16);
            Put_Value (Dest, State, Lit, Chunk);
            for I in 0 .. Chunk - 1 loop
               Put_Byte
                 (Dest, State, Source (Source'First + Done_N + I));
            end loop;
            Done_N := Done_N + Chunk;
         end loop;
         if Source'Length = 0 then
            Literal_Table (Lit, 1);
            Off.Count := 0;
            Lns.Count := 0;
            Write_Table (Dest, State, Lit);
            Write_Table (Dest, State, Off);
            Write_Table (Dest, State, Lns);
            Put_Bits (Dest, State, 0, 16);
         end if;
      end if;
      if State.Bad then
         return Overrun;
      end if;
      Body_At := Dest'First + 18;
      Sum_P := Crc16 (Dest (Body_At .. State.Pos - 1));
      Sum_U := Crc16 (Source);
      Dest (Dest'First) := Byte (Character'Pos ('R'));
      Dest (Dest'First + 1) := Byte (Character'Pos ('N'));
      Dest (Dest'First + 2) := Byte (Character'Pos ('C'));
      Dest (Dest'First + 3) := 1;
      Put_Be32 (Dest, Dest'First + 4, U32 (Source'Length));
      Put_Be32
        (Dest, Dest'First + 8, U32 (State.Pos - Body_At));
      Put_Be16 (Dest, Dest'First + 12, Sum_U);
      Put_Be16 (Dest, Dest'First + 14, Sum_P);
      Put_Be16 (Dest, Dest'First + 16, 0);
      Used := State.Pos - Dest'First;
      return Done;
   end Pack;
end Megacorp.RNC;
