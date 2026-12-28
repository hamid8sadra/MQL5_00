//+------------------------------------------------------------------+
//|                                                    InfoPanel.mqh |
//|                                       Copyright 2026, Mehdi Safar|
//|                         https://www.mql5.com/en/users/lzurawski1 |
//+------------------------------------------------------------------+
//| Text panel for chart objects.                                    |
//|                                                                  |
//|   - N text lines, anchored to any of the four chart corners       |
//|   - optional background box                                       |
//|   - optional frame, optionally with chamfered ("carved") corners  |
//|   - everything is owned by one object prefix and removed by       |
//|     Deinit()                                                      |
//|                                                                  |
//| Coordinates are resolved to absolute chart pixels on every Draw(),|
//| so the panel keeps its place when the chart is resized. Call      |
//| Draw() from OnChartEvent() on CHARTEVENT_CHART_CHANGE.            |
//|                                                                  |
//| Usage:                                                            |
//|   CInfoPanel panel;                                               |
//|                                                                  |
//|   int OnInit() {                                                  |
//|      if(!panel.Init(ChartID(), "MY_INFO_", PANEL_TOP_LEFT, 12, 18,|
//|                     4))          // 4 lines                       |
//|         return(INIT_FAILED);                                      |
//|      panel.Fill(true, C'20,20,20');                               |
//|      panel.Border(true, clrDimGray, 1, 6);   // 1 px, 6 px bevel  |
//|      return(INIT_SUCCEEDED);                                      |
//|   }                                                               |
//|                                                                  |
//|   void OnCalculate(...) {                                         |
//|      panel.Set(0, "line one");                                    |
//|      panel.Set(1, "line two");                                    |
//|      panel.Draw();                                                |
//|   }                                                               |
//|                                                                  |
//|   void OnDeinit(const int reason) { panel.Deinit(); }             |
//+------------------------------------------------------------------+
#ifndef INFO_PANEL_MQH
#define INFO_PANEL_MQH

#define INFO_PANEL_MAX_BEVEL 20   // hard limit for the chamfer, pixels

//+------------------------------------------------------------------+
//| Anchor corner for the whole panel                                |
//+------------------------------------------------------------------+
enum ENUM_PANEL_CORNER
{
   PANEL_TOP_LEFT     = 0,   // Top left
   PANEL_TOP_RIGHT    = 1,   // Top right
   PANEL_BOTTOM_LEFT  = 2,   // Bottom left
   PANEL_BOTTOM_RIGHT = 3    // Bottom right
};

//+------------------------------------------------------------------+
//| CInfoPanel                                                       |
//+------------------------------------------------------------------+
class CInfoPanel
{
private:
   long              m_chart;
   string            m_prefix;
   ENUM_PANEL_CORNER m_corner;
   int               m_x;              // offset from the corner, pixels
   int               m_y;
   int               m_lines;
   int               m_font_size;
   string            m_font;
   color             m_text_color;
   int               m_line_h;
   int               m_pad_x;
   int               m_pad_y;
   int               m_min_width;
   bool              m_fill;
   color             m_bg_color;
   bool              m_border;
   color             m_border_color;
   int               m_border_w;
   int               m_bevel;
   bool              m_visible;
   int               m_width;
   int               m_height;
   int               m_frame_count;
   int               m_frame_used;
   string            m_text[];

   //--- object names
   string Name(const string tag, const int idx) { return(m_prefix + tag + IntegerToString(idx)); }

   //--- one filled rectangle in absolute chart pixels
   bool Rect(const int idx, const int x, const int y, const int w, const int h,
             const color bg, const color frame, const ENUM_BORDER_TYPE type)
   {
      if(w <= 0 || h <= 0)
         return(false);
      const string name = Name("_box", idx);
      if(ObjectFind(m_chart, name) < 0) {
         if(!ObjectCreate(m_chart, name, OBJ_RECTANGLE_LABEL, 0, 0, 0))
            return(false);
         ObjectSetInteger(m_chart, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
         ObjectSetInteger(m_chart, name, OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER);
         ObjectSetInteger(m_chart, name, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(m_chart, name, OBJPROP_SELECTED, false);
         ObjectSetInteger(m_chart, name, OBJPROP_HIDDEN, true);
         ObjectSetInteger(m_chart, name, OBJPROP_BACK, false);
         ObjectSetInteger(m_chart, name, OBJPROP_ZORDER, 0);
      }
      ObjectSetInteger(m_chart, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(m_chart, name, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(m_chart, name, OBJPROP_XSIZE, w);
      ObjectSetInteger(m_chart, name, OBJPROP_YSIZE, h);
      ObjectSetInteger(m_chart, name, OBJPROP_BGCOLOR, bg);
      ObjectSetInteger(m_chart, name, OBJPROP_COLOR, frame);
      ObjectSetInteger(m_chart, name, OBJPROP_BORDER_TYPE, type);
      return(true);
   }

   //--- one frame segment, index is allocated by the caller
   void Segment(const int x, const int y, const int w, const int h)
   {
      const int idx = m_frame_used++;
      Rect(idx, x, y, w, h, m_border_color, m_border_color, BORDER_FLAT);
   }

   //--- delete frame segments left over from an earlier, larger layout
   void TrimFrame()
   {
      for(int i = m_frame_used; i < m_frame_count; i++) {
         const string name = Name("_box", i);
         if(ObjectFind(m_chart, name) >= 0)
            ObjectDelete(m_chart, name);
      }
      m_frame_count = m_frame_used;
   }

   //--- straight runs plus four chamfered corners
   void Frame(const int x, const int y, const int w, const int h)
   {
      const int t = m_border_w;
      int       b = m_bevel;
      if(b * 2 >= w - 2 * t)
         b = (w - 2 * t) / 2 - 1;
      if(b * 2 >= h - 2 * t)
         b = (h - 2 * t) / 2 - 1;
      if(b < 0)
         b = 0;

      //--- top, bottom, left, right (shortened by the chamfer)
      Segment(x + b,     y,             w - 2 * b, t);
      Segment(x + b,     y + h - t,     w - 2 * b, t);
      Segment(x,         y + b,         t,         h - 2 * b);
      Segment(x + w - t, y + b,         t,         h - 2 * b);

      //--- carved corners: one small block per pixel of the 45 degree cut
      for(int k = 0; k < b; k++) {
         Segment(x + b - (k + 1),     y + k,             t, t);   // top left
         Segment(x + w - b + k,       y + k,             t, t);   // top right
         Segment(x + b - (k + 1),     y + h - (k + 1),   t, t);   // bottom left
         Segment(x + w - b + k,       y + h - (k + 1),   t, t);   // bottom right
      }
      TrimFrame();
   }

   //--- delete every object that carries our prefix
   void Purge()
   {
      const int total = ObjectsTotal(m_chart, -1, -1);
      for(int i = total - 1; i >= 0; i--) {
         const string name = ObjectName(m_chart, i, -1, -1);
         if(StringFind(name, m_prefix) == 0)
            ObjectDelete(m_chart, name);
      }
   }

public:
                     CInfoPanel();
   bool              Init(const long chart, const string prefix,
                          const ENUM_PANEL_CORNER corner,
                          const int x, const int y, const int lines,
                          const int font_size = 8,
                          const string font   = "Consolas",
                          const color text_color = clrSilver);
   void              Deinit();

   //--- appearance
   void              Fill(const bool on, const color bg_color = clrBlack);
   void              Border(const bool on, const color border_color = clrDimGray,
                            const int width = 1, const int bevel = 6);
   void              Padding(const int pad_x, const int pad_y, const int line_height, const int min_width = 0);
   void              TextColor(const color clr) { m_text_color = clr; }
   void              Move(const ENUM_PANEL_CORNER corner, const int x, const int y);
   void              Resize(const int lines);

   //--- content
   void              Set(const int line, const string text);
   void              Clear();
   void              Show(const bool on);
   void              Draw();

   //--- state
   int               Lines()  const { return(m_lines);     }
   int               Width()  const { return(m_width);     }
   int               Height() const { return(m_height);    }
   bool              Visible() const { return(m_visible); }
};

//+------------------------------------------------------------------+
//| Constructor: sensible defaults, nothing is drawn yet             |
//+------------------------------------------------------------------+
CInfoPanel::CInfoPanel()
{
   m_chart        = 0;
   m_prefix       = "";
   m_corner       = PANEL_TOP_LEFT;
   m_x            = 10;
   m_y            = 10;
   m_lines        = 0;
   m_font_size    = 8;
   m_font         = "Consolas";
   m_text_color   = clrSilver;
   m_line_h       = 16;
   m_pad_x        = 8;
   m_pad_y        = 6;
   m_min_width    = 0;
   m_fill         = false;
   m_bg_color     = clrBlack;
   m_border       = false;
   m_border_color = clrDimGray;
   m_border_w     = 1;
   m_bevel        = 6;
   m_visible      = true;
   m_width        = 0;
   m_height       = 0;
   m_frame_count  = 0;
   m_frame_used   = 0;
   ArrayResize(m_text, 0);
}

//+------------------------------------------------------------------+
//| Init: bind to a chart, allocate the line list                    |
//+------------------------------------------------------------------+
bool CInfoPanel::Init(const long chart, const string prefix,
                      const ENUM_PANEL_CORNER corner,
                      const int x, const int y, const int lines,
                      const int font_size, const string font, const color text_color)
{
   if(lines <= 0)
      return(false);

   m_chart      = (chart == 0 ? ChartID() : chart);
   m_prefix     = prefix;
   m_corner     = corner;
   m_x          = x;
   m_y          = y;
   m_lines      = lines;
   m_font_size  = (font_size > 0 ? font_size : 8);
   m_font       = (font == "" ? "Consolas" : font);
   m_text_color = text_color;

   ArrayResize(m_text, m_lines);
   for(int i = 0; i < m_lines; i++)
      m_text[i] = "";

   //--- the prefix must be unique per instance, otherwise two panels fight
   if(StringLen(m_prefix) == 0)
      m_prefix = StringFormat("INFO_%d_", m_chart);

   Purge();
   return(true);
}

//+------------------------------------------------------------------+
//| Deinit: remove everything this instance created                  |
//+------------------------------------------------------------------+
void CInfoPanel::Deinit()
{
   Purge();
   m_frame_count = 0;
   m_frame_used  = 0;
}

//+------------------------------------------------------------------+
//| Appearance setters                                               |
//+------------------------------------------------------------------+
void CInfoPanel::Fill(const bool on, const color bg_color)
{
   m_fill     = on;
   m_bg_color = bg_color;
}

void CInfoPanel::Border(const bool on, const color border_color, const int width, const int bevel)
{
   m_border       = on;
   m_border_color = border_color;
   m_border_w     = (width < 1 ? 1 : (width > 4 ? 4 : width));
   m_bevel        = (bevel < 0 ? 0 : (bevel > INFO_PANEL_MAX_BEVEL ? INFO_PANEL_MAX_BEVEL : bevel));
}

void CInfoPanel::Padding(const int pad_x, const int pad_y, const int line_height, const int min_width)
{
   m_pad_x     = (pad_x < 0 ? 0 : pad_x);
   m_pad_y     = (pad_y < 0 ? 0 : pad_y);
   m_line_h    = (line_height < 8 ? 8 : line_height);
   m_min_width = (min_width < 0 ? 0 : min_width);
}

void CInfoPanel::Move(const ENUM_PANEL_CORNER corner, const int x, const int y)
{
   m_corner = corner;
   m_x      = x;
   m_y      = y;
}

void CInfoPanel::Resize(const int lines)
{
   if(lines <= 0)
      return;
   const int old = m_lines;
   m_lines = lines;
   ArrayResize(m_text, m_lines);
   for(int i = old; i < m_lines; i++)
      m_text[i] = "";
}

//+------------------------------------------------------------------+
//| Content                                                          |
//+------------------------------------------------------------------+
void CInfoPanel::Set(const int line, const string text)
{
   if(line < 0 || line >= m_lines)
      return;
   m_text[line] = text;
}

void CInfoPanel::Clear()
{
   for(int i = 0; i < m_lines; i++) {
      m_text[i] = "";
      const string name = Name("_lbl", i);
      if(ObjectFind(m_chart, name) >= 0)
         ObjectSetString(m_chart, name, OBJPROP_TEXT, "");
   }
}

void CInfoPanel::Show(const bool on)
{
   m_visible = on;
   if(!m_visible) {
      Purge();
      m_frame_count = 0;
      m_frame_used  = 0;
      for(int i = 0; i < m_lines; i++) {
         const string name = Name("_lbl", i);
         if(ObjectFind(m_chart, name) >= 0)
            ObjectDelete(m_chart, name);
      }
   }
}

//+------------------------------------------------------------------+
//| Draw: measure, place, paint                                      |
//+------------------------------------------------------------------+
void CInfoPanel::Draw()
{
   if(!m_visible || m_lines <= 0)
      return;

   //--- widest line decides the box width
   TextSetFont(m_font, -m_font_size * 10, FW_NORMAL);
   int max_w = 0;
   for(int i = 0; i < m_lines; i++) {
      if(StringLen(m_text[i]) == 0)
         continue;
      uint w = 0, h = 0;
      if(TextGetSize(m_text[i], w, h) && (int)w > max_w)
         max_w = (int)w;
   }

   m_width  = max_w + 2 * m_pad_x;
   if(m_width < m_min_width)
      m_width = m_min_width;
   m_height = m_lines * m_line_h + 2 * m_pad_y;
   if(m_width <= 0 || m_height <= 0)
      return;

   //--- resolve the corner to absolute pixels, so every child object
   //--- can be created with CORNER_LEFT_UPPER and plain coordinates
   const int chart_w = (int)ChartGetInteger(m_chart, CHART_WIDTH_IN_PIXELS);
   const int chart_h = (int)ChartGetInteger(m_chart, CHART_HEIGHT_IN_PIXELS);
   int ox = m_x;
   int oy = m_y;
   switch(m_corner) {
      case PANEL_TOP_RIGHT:    ox = chart_w - m_x - m_width;  oy = m_y;                        break;
      case PANEL_BOTTOM_LEFT:  ox = m_x;                      oy = chart_h - m_y - m_height;   break;
      case PANEL_BOTTOM_RIGHT: ox = chart_w - m_x - m_width;  oy = chart_h - m_y - m_height;   break;
      default:                 ox = m_x;                      oy = m_y;                        break;
   }
   if(ox < 0)
      ox = 0;
   if(oy < 0)
      oy = 0;

   //--- background
   if(m_fill)
      Rect(0, ox, oy, m_width, m_height, m_bg_color, m_bg_color, BORDER_FLAT);
   else {
      const string name = Name("_box", 0);
      if(ObjectFind(m_chart, name) >= 0)
         ObjectDelete(m_chart, name);
   }

   //--- frame
   m_frame_used = m_fill ? 1 : 0;
   if(m_border)
      Frame(ox, oy, m_width, m_height);
   else
      TrimFrame();

   //--- text lines
   const int text_x = ox + m_pad_x;
   const int text_y = oy + m_pad_y;
   for(int i = 0; i < m_lines; i++) {
      const string name = Name("_lbl", i);
      if(ObjectFind(m_chart, name) < 0) {
         if(!ObjectCreate(m_chart, name, OBJ_LABEL, 0, 0, 0))
            continue;
         ObjectSetInteger(m_chart, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
         ObjectSetInteger(m_chart, name, OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER);
         ObjectSetInteger(m_chart, name, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(m_chart, name, OBJPROP_HIDDEN, true);
         ObjectSetInteger(m_chart, name, OBJPROP_ZORDER, 1);
         ObjectSetInteger(m_chart, name, OBJPROP_FONTSIZE, m_font_size);
         ObjectSetString(m_chart, name, OBJPROP_FONT, m_font);
      }
      ObjectSetInteger(m_chart, name, OBJPROP_XDISTANCE, text_x);
      ObjectSetInteger(m_chart, name, OBJPROP_YDISTANCE, text_y + i * m_line_h);
      ObjectSetInteger(m_chart, name, OBJPROP_COLOR, m_text_color);
      ObjectSetString(m_chart, name, OBJPROP_TEXT, m_text[i]);
   }
}

#endif
//+------------------------------------------------------------------+
