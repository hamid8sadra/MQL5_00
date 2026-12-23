//+------------------------------------------------------------------+
//| CBoxPainter.mqh                                                  |
//| Chart objects for boxes: levels, border and profit label          |
//+------------------------------------------------------------------+
#ifndef CBOXTRADER_PAINTER_MQH
#define CBOXTRADER_PAINTER_MQH

#property strict

#include "BoxTypes.mqh"
#include "CBoxMarket.mqh"

class CBoxPainter
{
private:

   int  m_magic_number;
   int  m_levels_length;
   int  m_levels_width;
   int  m_border_width;
   int  m_font_size;

   bool m_draw_lines;

   //--- Object names are keyed by magic and creation time so a box keeps
   //--- its visuals while it moves through the history slots.
   string Prefix(const SBoxData &box)
   {
      return StringFormat("CBT_%d_%I64d_",
                          m_magic_number,
                          (long)box.created_time);
   }

   datetime LineEnd(const datetime start)
   {
      int seconds = PeriodSeconds(_Period);

      if(seconds <= 0)
         seconds = 60;

      return start + seconds * MathMax(1, m_levels_length);
   }

   //--- Yellow-ish accent for the PRICE_ZERO reference level and the
   //--- boundary levels with their profit labels.
   color AccentColor()
   {
      return clrGold;
   }

   color LevelColor(const SBoxLevel &level)
   {
      if(level.type == LEVEL_PRICE_ZERO)
         return AccentColor();

      if(BoxLevelTypeIsBoundary(level.type))
         return AccentColor();

      if(level.profit > 0.0)
         return clrDodgerBlue;

      if(level.profit < 0.0)
         return clrRed;

      return clrGray;
   }

   color LevelTextColor(const SBoxLevel &level)
   {
      if(BoxLevelTypeIsBoundary(level.type))
         return AccentColor();

      return LevelColor(level);
   }

   //--- The box profit label stays tied to the input font size but is
   //--- rendered slightly larger and bold so it reads as the box header.
   int LabelFontSize()
   {
      return m_font_size + 2;
   }

   //--- Profit label sits one box height above the upper boundary so it
   //--- never collides with the level lines.
   double LabelPrice(const SBoxData &box)
   {
      double point = CBoxMarket::Point(box.symbol);

      for(int i = 0; i < ArraySize(box.levels); i++)
      {
         if(box.levels[i].type != LEVEL_BOUNDARY_UPPER)
            continue;

         if(box.levels[i].price > 0.0 && point > 0.0)
            return box.levels[i].price + (double)box.movement_points * point;

         break;
      }

      double price = ChartGetDouble(0, CHART_PRICE_MAX);

      if(price <= 0.0)
         price = CBoxMarket::Ask(box.symbol);

      return price;
   }

   //--- Boundary labels show the best / worst box profit reached so far.
   string LevelText(const SBoxData &box, const int level_index)
   {
      SBoxLevel level = box.levels[level_index];

      if(level.type == LEVEL_BOUNDARY_UPPER)
         return DoubleToString(box.box_profit_max, 2);

      if(level.type == LEVEL_BOUNDARY_LOWER)
         return DoubleToString(box.box_profit_min, 2);

      string text = level.position_type;

      if(level.type != LEVEL_PRICE_ZERO)
         text += " " + DoubleToString(level.profit, 2);

      return text;
   }

   void DrawLevel(const SBoxData &box, const int level_index)
   {
      string prefix = Prefix(box);

      string line_name = prefix + "LEVEL_" +
                         IntegerToString(level_index);

      string text_name = prefix + "TEXT_" +
                         IntegerToString(level_index);

      datetime start = box.created_time;
      datetime end   = LineEnd(start);
      double   price = box.levels[level_index].price;

      if(ObjectFind(0, line_name) < 0)
      {
         ObjectCreate(0, line_name, OBJ_TREND, 0,
                      start, price, end, price);
      }

      ObjectMove(0, line_name, 0, start, price);
      ObjectMove(0, line_name, 1, end, price);

      color c = LevelColor(box.levels[level_index]);

      ObjectSetInteger(0, line_name, OBJPROP_COLOR, c);
      ObjectSetInteger(0, line_name, OBJPROP_WIDTH, m_levels_width);
      ObjectSetInteger(0, line_name, OBJPROP_STYLE, STYLE_DOT);
      ObjectSetInteger(0, line_name, OBJPROP_RAY_LEFT, false);
      ObjectSetInteger(0, line_name, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, line_name, OBJPROP_BACK, true);
      ObjectSetInteger(0, line_name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, line_name, OBJPROP_HIDDEN, true);

      //--- PRICE_ZERO is a plain reference line: no text label.
      if(box.levels[level_index].type == LEVEL_PRICE_ZERO)
         return;

      if(ObjectFind(0, text_name) < 0)
         ObjectCreate(0, text_name, OBJ_TEXT, 0, start, price);

      ObjectMove(0, text_name, 0, start, price);

      ObjectSetString(0, text_name, OBJPROP_TEXT,
                      LevelText(box, level_index));
      ObjectSetInteger(0, text_name, OBJPROP_COLOR,
                      LevelTextColor(box.levels[level_index]));
      ObjectSetInteger(0, text_name, OBJPROP_FONTSIZE, m_font_size);
      ObjectSetInteger(0, text_name, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, text_name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, text_name, OBJPROP_HIDDEN, true);
   }

public:

   CBoxPainter()
   {
      m_magic_number  = 0;
      m_levels_length = 30;
      m_levels_width  = 1;
      m_border_width  = 1;
      m_font_size     = 8;
      m_draw_lines    = true;
   }

   //--- Settings

   void Configure(const int magic_number,
                  const int levels_length,
                  const int levels_width,
                  const int border_width,
                  const int font_size)
   {
      m_magic_number  = magic_number;
      m_levels_length = MathMax(1, levels_length);
      m_levels_width  = MathMax(1, levels_width);
      m_border_width  = MathMax(1, border_width);
      m_font_size     = MathMax(1, font_size);
   }

   bool DrawLines() { return m_draw_lines; }
   void SetDrawLines(const bool value) { m_draw_lines = value; }

   int GetLevelsLength() { return m_levels_length; }
   void SetLevelsLength(const int value)
   {
      m_levels_length = MathMax(1, value);
   }

   int GetLevelsWidth() { return m_levels_width; }
   void SetLevelsWidth(const int value)
   {
      m_levels_width = MathMax(1, value);
   }

   int GetBorderWidth() { return m_border_width; }
   void SetBorderWidth(const int value)
   {
      m_border_width = MathMax(1, value);
   }

   int GetFontSize() { return m_font_size; }
   void SetFontSize(const int value)
   {
      m_font_size = MathMax(1, value);
   }

   //--- Objects

   void Draw(const SBoxData &box)
   {
      if(!m_draw_lines)
         return;

      string prefix = Prefix(box);

      string vline = prefix + "VLINE";
      string label = prefix + "LABEL";

      datetime start = box.created_time;

      if(ObjectFind(0, vline) < 0)
         ObjectCreate(0, vline, OBJ_VLINE, 0, start, 0);

      ObjectMove(0, vline, 0, start, 0);

      ObjectSetInteger(0, vline, OBJPROP_COLOR, clrGray);
      ObjectSetInteger(0, vline, OBJPROP_WIDTH, m_border_width);
      ObjectSetInteger(0, vline, OBJPROP_BACK, true);
      ObjectSetInteger(0, vline, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, vline, OBJPROP_HIDDEN, true);

      if(ObjectFind(0, label) < 0)
         ObjectCreate(0, label, OBJ_TEXT, 0,
                      start, LabelPrice(box));

      ObjectSetInteger(0, label, OBJPROP_COLOR, clrGray);
      ObjectSetInteger(0, label, OBJPROP_FONTSIZE, LabelFontSize());
      ObjectSetString(0, label, OBJPROP_FONT, "Arial Bold");
      ObjectSetInteger(0, label, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, label, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, label, OBJPROP_HIDDEN, true);

      for(int i = 0; i < ArraySize(box.levels); i++)
         DrawLevel(box, i);

      UpdateVisual(box);
   }

   void UpdateVisual(const SBoxData &box)
   {
      if(!m_draw_lines)
         return;

      string prefix = Prefix(box);

      color c = clrGray;

      if(box.box_profit > 0.0)
         c = clrDodgerBlue;
      else if(box.box_profit < 0.0)
         c = clrRed;

      string label = prefix + "LABEL";
      string vline = prefix + "VLINE";

      if(ObjectFind(0, label) >= 0)
      {
         ObjectMove(0, label, 0, box.created_time, LabelPrice(box));

         ObjectSetInteger(0, label, OBJPROP_FONTSIZE, LabelFontSize());
         ObjectSetString(0, label, OBJPROP_FONT, "Arial Bold");

         ObjectSetString(0, label, OBJPROP_TEXT,
                         DoubleToString(box.box_profit, 2) +
                         " - " + IntegerToString(m_magic_number));

         ObjectSetInteger(0, label, OBJPROP_COLOR, c);
      }

      if(ObjectFind(0, vline) >= 0)
         ObjectSetInteger(0, vline, OBJPROP_COLOR, c);

      for(int i = 0; i < ArraySize(box.levels); i++)
      {
         string name = prefix + "LEVEL_" + IntegerToString(i);
         string text_name = prefix + "TEXT_" + IntegerToString(i);

         color level_color = LevelColor(box.levels[i]);

         if(ObjectFind(0, name) >= 0)
            ObjectSetInteger(0, name, OBJPROP_COLOR, level_color);

         if(box.levels[i].type == LEVEL_PRICE_ZERO)
         {
            if(ObjectFind(0, text_name) >= 0)
               ObjectDelete(0, text_name);

            continue;
         }

         if(ObjectFind(0, text_name) >= 0)
         {
            ObjectSetString(0, text_name, OBJPROP_TEXT,
                            LevelText(box, i));
            ObjectSetInteger(0, text_name, OBJPROP_COLOR,
                             LevelTextColor(box.levels[i]));
         }
      }
   }

   //--- Moves the box border to the first execution time.
   void MoveBorder(const SBoxData &box, const datetime time)
   {
      string vline = Prefix(box) + "VLINE";

      if(ObjectFind(0, vline) >= 0)
         ObjectMove(0, vline, 0, time, 0);
   }

   void Delete(const SBoxData &box)
   {
      ObjectsDeleteAll(0, Prefix(box));
   }
};

#endif // CBOXTRADER_PAINTER_MQH
//+------------------------------------------------------------------+
