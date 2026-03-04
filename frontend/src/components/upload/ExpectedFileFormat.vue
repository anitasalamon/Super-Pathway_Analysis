<script setup lang="ts">
import { ref } from 'vue'

const expanded = ref(true)

const exampleRows = [
  { gene: 'Acta2', fc: '2.45', padj: '0.0003' },
  { gene: 'Myh11', fc: '-1.82', padj: '0.0120' },
  { gene: 'Fn1', fc: '3.10', padj: '0.0001' },
  { gene: 'Lgals3', fc: '1.67', padj: '0.0410' },
]

const columnGroups = [
  {
    label: 'Gene',
    names: ['gene', 'symbol', 'gene_symbol', 'Gene', 'SYMBOL', 'mgi_symbol', 'gene_name'],
  },
  {
    label: 'Log2 Fold Change',
    names: ['log2FC', 'log2FoldChange', 'avg_log2FC', 'logFC', 'FC*'],
  },
  {
    label: 'Adjusted P-value',
    names: ['padj', 'p_val_adj', 'FDR', 'adj.P.Val', 'qvalue', 'p.adjust'],
  },
]
</script>

<template>
  <div class="card overflow-hidden">
    <button
      class="w-full flex items-center gap-3 p-4 text-left hover:bg-slate-50 transition-colors"
      @click="expanded = !expanded"
    >
      <!-- Table icon -->
      <svg class="w-5 h-5 text-slate-400 flex-shrink-0" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.5">
        <path stroke-linecap="round" stroke-linejoin="round" d="M3.375 19.5h17.25m-17.25 0a1.125 1.125 0 01-1.125-1.125M3.375 19.5h7.5c.621 0 1.125-.504 1.125-1.125m-9.75 0V5.625m0 12.75v-1.5c0-.621.504-1.125 1.125-1.125m18.375 2.625V5.625m0 12.75c0 .621-.504 1.125-1.125 1.125m1.125-1.125v-1.5c0-.621-.504-1.125-1.125-1.125m0 3.75h-7.5A1.125 1.125 0 0112 18.375m9.75-12.75c0-.621-.504-1.125-1.125-1.125H3.375c-.621 0-1.125.504-1.125 1.125m19.5 0v1.5c0 .621-.504 1.125-1.125 1.125M2.25 5.625v1.5c0 .621.504 1.125 1.125 1.125m0 0h17.25m-17.25 0h7.5c.621 0 1.125.504 1.125 1.125M3.375 8.25c-.621 0-1.125.504-1.125 1.125v1.5c0 .621.504 1.125 1.125 1.125m17.25-3.75h-7.5c-.621 0-1.125.504-1.125 1.125m8.625-1.125c.621 0 1.125.504 1.125 1.125v1.5c0 .621-.504 1.125-1.125 1.125m-17.25 0h7.5m-7.5 0c-.621 0-1.125.504-1.125 1.125v1.5c0 .621.504 1.125 1.125 1.125M12 10.875v-1.5m0 1.5c0 .621-.504 1.125-1.125 1.125M12 10.875c0 .621.504 1.125 1.125 1.125m-2.25 0c.621 0 1.125.504 1.125 1.125M13.125 12h7.5m-7.5 0c-.621 0-1.125.504-1.125 1.125M20.625 12c.621 0 1.125.504 1.125 1.125v1.5c0 .621-.504 1.125-1.125 1.125m-17.25 0h7.5M12 14.625v-1.5m0 1.5c0 .621-.504 1.125-1.125 1.125M12 14.625c0 .621.504 1.125 1.125 1.125m-2.25 0c.621 0 1.125.504 1.125 1.125m0 0v1.5c0 .621-.504 1.125-1.125 1.125" />
      </svg>
      <div class="flex-1">
        <span class="text-sm font-semibold text-slate-700">Expected File Format</span>
        <span class="text-xs text-slate-400 ml-2">click to {{ expanded ? 'collapse' : 'expand' }}</span>
      </div>
      <svg
        class="w-4 h-4 text-slate-400 transition-transform"
        :class="{ 'rotate-180': expanded }"
        fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"
      >
        <path stroke-linecap="round" stroke-linejoin="round" d="M19.5 8.25l-7.5 7.5-7.5-7.5" />
      </svg>
    </button>

    <div v-if="expanded" class="px-4 pb-4 space-y-4">
      <p class="text-sm text-slate-600">
        Upload the output from any differential expression tool (DESeq2, limma, edgeR, Seurat, etc.).
        Your file should contain at minimum: gene identifiers, log2 fold change values, and adjusted p-values.
      </p>

      <!-- Example table -->
      <div class="overflow-x-auto">
        <table class="w-full text-sm border border-slate-200 rounded-lg overflow-hidden">
          <thead>
            <tr class="bg-slate-50">
              <th class="px-3 py-2 text-left text-xs font-medium text-slate-500">gene</th>
              <th class="px-3 py-2 text-left text-xs font-medium text-slate-500">log2FoldChange</th>
              <th class="px-3 py-2 text-left text-xs font-medium text-slate-500">padj</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="(row, i) in exampleRows" :key="i" class="border-t border-slate-100">
              <td class="px-3 py-1.5 font-mono text-xs text-slate-700">{{ row.gene }}</td>
              <td
                class="px-3 py-1.5 font-mono text-xs font-medium"
                :class="parseFloat(row.fc) >= 0 ? 'text-rose-600' : 'text-indigo-500'"
              >
                {{ row.fc }}
              </td>
              <td class="px-3 py-1.5 font-mono text-xs text-slate-600">{{ row.padj }}</td>
            </tr>
          </tbody>
        </table>
      </div>

      <!-- Accepted column names -->
      <div>
        <h4 class="text-xs font-semibold text-slate-500 uppercase tracking-wide mb-2">
          Accepted column names (auto-detected)
        </h4>
        <div class="grid grid-cols-3 gap-3">
          <div v-for="group in columnGroups" :key="group.label">
            <p class="text-xs font-medium text-slate-700 mb-1">{{ group.label }}</p>
            <div class="flex flex-wrap gap-1">
              <code
                v-for="name in group.names"
                :key="name"
                class="px-1.5 py-0.5 bg-slate-100 text-slate-600 text-xs rounded font-mono"
              >{{ name }}</code>
            </div>
          </div>
        </div>
      </div>

      <!-- Info box -->
      <div class="border-l-4 border-indigo-400 bg-indigo-50 p-3 rounded-r-lg">
        <p class="text-xs text-indigo-800">
          <strong>Positive</strong> log2FC = upregulated (higher in treatment),
          <strong>negative</strong> log2FC = downregulated (lower in treatment).
          Only genes with adjusted p-value below your threshold are used.
        </p>
      </div>

      <!-- Footnote -->
      <p class="text-xs text-slate-400 italic">
        *FC and foldchange columns are automatically converted to log2 scale.
      </p>
    </div>
  </div>
</template>
