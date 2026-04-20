<script>
import { format, parseISO } from 'date-fns';

const COLOR_STYLES = {
  default: {
    bg: 'rgb(var(--n-brand) / 0.12)',
    border: 'rgb(var(--n-brand))',
    text: 'rgb(var(--n-slate-12))',
  },
  1: { bg: '#dbe4ff', border: '#7986cb', text: '#283593' },
  2: { bg: '#d4f5e2', border: '#33b679', text: '#1b5e20' },
  3: { bg: '#ecd6ff', border: '#8e24aa', text: '#6a1b9a' },
  4: { bg: '#ffd5d1', border: '#e67c73', text: '#b71c1c' },
  5: { bg: '#fde99b', border: '#f6bf26', text: '#6d4c10' },
  6: { bg: '#ffdcb9', border: '#f4511e', text: '#bf360c' },
  7: { bg: '#b9ecef', border: '#039be5', text: '#00696e' },
  8: { bg: '#ededed', border: '#616161', text: '#424242' },
  9: { bg: '#c6d4fa', border: '#3f51b5', text: '#1a237e' },
  10: { bg: '#cce9c6', border: '#0b8043', text: '#1b5e20' },
  11: { bg: '#f5bdbf', border: '#d50000', text: '#b71c1c' },
};

function hexWithAlpha(hex, alpha) {
  const r = parseInt(hex.slice(1, 3), 16);
  const g = parseInt(hex.slice(3, 5), 16);
  const b = parseInt(hex.slice(5, 7), 16);
  return `rgba(${r}, ${g}, ${b}, ${alpha})`;
}

export default {
  name: 'EventCard',

  props: {
    event: { type: Object, required: true },
    // false = flow in all-day strip (relative), true = absolute inside timed grid
    positioned: { type: Boolean, default: true },
  },

  emits: ['click'],

  computed: {
    colorStyle() {
      // Per-event color_id takes priority (Google's 11-color palette)
      if (this.event.color_id != null) {
        const c = COLOR_STYLES[this.event.color_id] || COLOR_STYLES.default;
        return {
          backgroundColor: c.bg,
          borderLeftColor: c.border,
          color: c.text,
        };
      }
      // Fallback: calendar background_color from Google CalendarListEntry
      if (this.event.background_color) {
        const hex = this.event.background_color;
        return {
          backgroundColor: hexWithAlpha(hex, 0.22),
          borderLeftColor: hex,
          color: '#1a1a1a',
        };
      }
      // Default brand color
      const c = COLOR_STYLES.default;
      return {
        backgroundColor: c.bg,
        borderLeftColor: c.border,
        color: c.text,
      };
    },
    timeLabel() {
      const t = this.event.start_time;
      if (!t || !t.includes('T')) return '';
      try {
        return format(parseISO(t), 'HH:mm');
      } catch {
        return '';
      }
    },
  },
};
</script>

<template>
  <button
    type="button"
    class="flex flex-col px-2 py-1 overflow-hidden text-left rounded-md border-l-[3px] shadow-sm cursor-pointer transition hover:shadow-md hover:z-10"
    :class="positioned ? 'absolute left-1 right-1' : 'relative w-full'"
    :style="colorStyle"
    @click="$emit('click', event)"
  >
    <span
      v-if="timeLabel"
      class="text-[10px] font-semibold leading-none opacity-80"
    >
      {{ timeLabel }}
    </span>
    <span class="text-xs font-medium leading-tight truncate">
      {{ event.title }}
    </span>
    <span
      v-if="event.professional"
      class="text-[10px] leading-tight truncate opacity-75"
    >
      {{ event.professional }}
    </span>
  </button>
</template>
