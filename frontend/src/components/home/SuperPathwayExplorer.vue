<script setup lang="ts">
import { ref } from 'vue'

interface SuperPathway {
  id: string
  name: string
  children: string[]
}

const superPathways: SuperPathway[] = [
  { id: 'autophagy', name: 'Autophagy', children: ['Chaperone Mediated Autophagy', 'Late Endosomal Microautophagy', 'Macroautophagy'] },
  { id: 'cell_cycle', name: 'Cell Cycle', children: ['Cell Cycle Checkpoints', 'Cell Cycle, Mitotic', 'Chromosome Maintenance'] },
  { id: 'cell_comm', name: 'Cell-Cell Communication', children: ['Cell Junction Organization', 'Nephrin Family Interactions', 'Signal Regulatory Protein Family Interactions'] },
  { id: 'cellular_resp', name: 'Cellular Responses to Stimuli', children: ['Cellular Responses to Mechanical Stimuli', 'Cellular Responses to Stress', 'Response to Metal Ions'] },
  { id: 'chromatin', name: 'Chromatin Organization', children: ['ATP-Dependent Chromatin Remodelers', 'Chromatin Modifying Enzymes'] },
  { id: 'circadian', name: 'Circadian Clock', children: ['BMAL1:CLOCK Activates Circadian Expression', 'Degradation of CRY and PER Proteins', 'Expression of BMAL, CLOCK, and NPAS2', 'Phosphorylated BMAL1:CLOCK Activates Core Clock Genes', 'Phosphorylation of BMAL1 and CLOCK', 'Phosphorylation of CRY:PER:Kinase Complex', 'Phosphorylation of CLOCK, Acetylation of BMAL1', 'RORA/B/C and NR1D1 Regulate Gene Expression', 'CRY:PER:Kinase Complex Represses BMAL:CLOCK'] },
  { id: 'development', name: 'Developmental Biology', children: ['Activation of HOX Genes', 'Adipogenesis', 'Cardiogenesis', 'Developmental Cell Lineages', 'Differentiation of T Cells', 'Gastrulation', 'Keratinization', 'Kidney Development', 'LGI-ADAM Interactions', 'Maternal to Zygotic Transition', 'MITF-M-Regulated Melanocyte Development', 'Myogenesis', 'Nervous System Development', 'Regulation of Beta-Cell Development', 'Signaling by Nodal', 'Granulopoiesis Regulation', 'Pluripotent Stem Cell Regulation', 'Testis Differentiation Regulation'] },
  { id: 'digestion', name: 'Digestion & Absorption', children: ['Digestion', 'Intestinal Absorption'] },
  { id: 'disease', name: 'Disease', children: ['Diseases of Cellular Stress Response', 'Diseases of DNA Repair', 'Diseases of Hemostasis', 'Diseases of Immune System', 'Diseases of Metabolism', 'Diseases of Mitotic Cell Cycle', 'Diseases of Programmed Cell Death', 'Diseases of Signal Transduction', 'Diseases of the Neuronal System', 'Disorders of Development', 'Disorders of Transmembrane Transporters', 'Infectious Disease'] },
  { id: 'dna_repair', name: 'DNA Repair', children: ['Base Excision Repair', 'DNA Damage Bypass', 'DNA Damage Reversal', 'DNA Double-Strand Break Repair', 'Mismatch Repair', 'Nucleotide Excision Repair'] },
  { id: 'dna_replication', name: 'DNA Replication', children: ['DNA Replication Pre-Initiation', 'Strand-Asynchronous Mitochondrial DNA Replication'] },
  { id: 'drug_adme', name: 'Drug ADME', children: ['Abacavir ADME', 'Aspirin ADME', 'Atorvastatin ADME', 'Azathioprine ADME', 'Ciprofloxacin ADME', 'Paracetamol ADME', 'Prednisone ADME', 'Ribavirin ADME'] },
  { id: 'ecm', name: 'ECM Organization', children: ['Collagen Formation', 'Degradation of the ECM', 'ECM Proteoglycans', 'Elastic Fibre Formation', 'Fibronectin Matrix Formation', 'Integrin Cell Surface Interactions', 'Invadopodia Formation', 'Laminin Interactions', 'Non-Integrin Membrane-ECM Interactions'] },
  { id: 'gene_expr', name: 'Gene Expression', children: ['Epigenetic Regulation of Gene Expression', 'Gene Silencing by RNA', 'RNA Polymerase I Transcription', 'RNA Polymerase II Transcription', 'RNA Polymerase III Transcription', 'Transcription from Mitochondrial Promoters'] },
  { id: 'hemostasis', name: 'Hemostasis', children: ['Cell Surface Interactions at Vascular Wall', 'Dissolution of Fibrin Clot', 'Megakaryocyte Development & Platelet Production', 'Formation of Fibrin Clot', 'Platelet Activation & Aggregation', 'Platelet Adhesion to Exposed Collagen', 'Platelet Homeostasis'] },
  { id: 'immune', name: 'Immune System', children: ['Adaptive Immune System', 'Cytokine Signaling in Immune System', 'Innate Immune System'] },
  { id: 'metabolism', name: 'Metabolism', children: ['Aerobic Respiration & Electron Transport', 'Biological Oxidations', 'Cytosolic Iron-Sulfur Cluster Assembly', 'Inositol Phosphate Metabolism', 'Integration of Energy Metabolism', 'Amino Acid Metabolism', 'Carbohydrate Metabolism', 'Lipid Metabolism', 'Nitric Oxide Metabolism', 'Nucleotide Metabolism', 'Porphyrin Metabolism', 'Vitamin & Cofactor Metabolism', 'Mitochondrial Iron-Sulfur Cluster Biogenesis', 'Pyrophosphate Hydrolysis', 'Reversible Hydration of CO\u2082'] },
  { id: 'protein_met', name: 'Metabolism of Proteins', children: ['Amyloid Fiber Formation', 'Mitochondrial Protein Degradation', 'Peptide Hormone Metabolism', 'Post-Translational Modification', 'Protein Folding', 'Protein Repair', 'IGF Transport & Uptake Regulation', 'Surfactant Metabolism', 'Translation'] },
  { id: 'rna_met', name: 'Metabolism of RNA', children: ['Deadenylation-Dependent mRNA Decay', 'IGF2BP RNA Binding', 'Non-Coding RNA Metabolism', 'Mitochondrial mRNA Modification', 'Mitochondrial RNA Degradation', 'mRNA Capping', 'mRNA Editing', 'Nonsense-Mediated Decay', 'Nuclear RNA Decay', 'Intron-Containing Pre-mRNA Processing', 'Intronless Pre-mRNA Processing', 'AU-Rich Element mRNA Stability', 'rRNA Processing', 'tRNA Processing'] },
  { id: 'muscle', name: 'Muscle Contraction', children: ['Cardiac Conduction', 'Smooth Muscle Contraction', 'Striated Muscle Contraction'] },
  { id: 'neuronal', name: 'Neuronal System', children: ['Potassium Channels', 'Protein-Protein Interactions at Synapses', 'Chemical Synapse Transmission', 'Electrical Synapse Transmission'] },
  { id: 'organelle', name: 'Organelle Biogenesis', children: ['Cilium Assembly', 'Mitochondrial Biogenesis'] },
  { id: 'cell_death', name: 'Programmed Cell Death', children: ['Apoptosis', 'Regulated Necrosis'] },
  { id: 'protein_loc', name: 'Protein Localization', children: ['Peroxisomal Membrane Protein Import', 'Tail-Anchored Protein ER Insertion', 'Mitochondrial Protein Import', 'Peroxisomal Protein Import'] },
  { id: 'reproduction', name: 'Reproduction', children: ['Fertilization', 'Meiosis', 'Primordial Germ Cell Specification'] },
  { id: 'sensory', name: 'Sensory Perception', children: ['Olfactory Signaling', 'Taste Perception', 'Sound Processing', 'Visual Phototransduction'] },
  { id: 'signal', name: 'Signal Transduction', children: ['Death Receptor Signaling', 'Integrin Signaling', 'Second Messenger Signaling', 'MAPK Family Cascades', 'mTOR Signalling', 'Erythropoietin Signaling', 'GPCR Signaling', 'Hedgehog Signaling', 'Hippo Signaling', 'Leptin Signaling', 'Non-Receptor Tyrosine Kinases', 'Notch Signaling', 'Nuclear Receptor Signaling', 'Receptor Tyrosine Kinases', 'Rho GTPases & RhoBTB3', 'TGF-beta Family Signaling', 'Wnt Signaling'] },
  { id: 'transport', name: 'Sm. Molecule Transport', children: ['ABC-Family Transport', 'Aquaporin Transport', 'Glycosphingolipid Transport', 'Intracellular O\u2082 Transport', 'Ion Channel Transport', 'Iron Uptake & Transport', 'Misc. Transport Events', 'Mitochondrial Ca\u00b2\u207a Transport', 'O\u2082/CO\u2082 Exchange in Erythrocytes', 'Lipoprotein Assembly & Clearance', 'SLC-Mediated Transport'] },
  { id: 'vesicle', name: 'Vesicle-Mediated Transport', children: ['Scavenger Receptor Ligand Binding', 'Membrane Trafficking'] },
]

const activeId = ref<string | null>(null)
const activeSp = ref<SuperPathway | null>(null)

function toggleSp(sp: SuperPathway) {
  if (activeId.value === sp.id) {
    activeId.value = null
    activeSp.value = null
  } else {
    activeId.value = sp.id
    activeSp.value = sp
  }
}
</script>

<template>
  <section class="bg-[#0f172a] py-24">
    <!-- Radial gradient overlay -->
    <div class="absolute inset-0 pointer-events-none" style="background: radial-gradient(ellipse at 50% 40%, rgba(37,99,235,0.08) 0%, transparent 70%)" />

    <div class="relative max-w-6xl mx-auto px-6">
      <h2 class="text-[22px] font-bold text-slate-100 text-center mb-3 reveal">The Super-Pathways</h2>
      <p class="text-center text-slate-400 text-sm mb-12 reveal">
        Click any super-pathway to explore its sub-pathways
      </p>

      <!-- Grid of glassmorphic node pills -->
      <div class="flex flex-wrap justify-center gap-2 mb-4 reveal">
        <button
          v-for="sp in superPathways"
          :key="sp.id"
          class="sp-node"
          :class="activeId === sp.id ? 'sp-node-active' : ''"
          @click="toggleSp(sp)"
        >
          <span>{{ sp.name }}</span>
          <span class="sp-count">{{ sp.children.length }}</span>
        </button>
      </div>

      <!-- Expansion panel -->
      <transition
        enter-active-class="transition-all duration-300 ease-out"
        leave-active-class="transition-all duration-200 ease-in"
        enter-from-class="opacity-0 -translate-y-2 max-h-0"
        enter-to-class="opacity-100 translate-y-0 max-h-[500px]"
        leave-from-class="opacity-100 translate-y-0 max-h-[500px]"
        leave-to-class="opacity-0 -translate-y-2 max-h-0"
      >
        <div v-if="activeSp" class="overflow-hidden rounded-xl border border-white/10 bg-white/5 backdrop-blur-sm p-5 mt-2">
          <div class="flex items-center justify-between mb-4">
            <div>
              <span class="text-white font-semibold text-sm">{{ activeSp.name }}</span>
              <span class="ml-2 text-[10px] text-blue-400 font-medium">
                Tier 1 &rarr; {{ activeSp.children.length }} Tier 2 sub-pathways
              </span>
            </div>
            <button
              class="text-slate-400 hover:text-white text-lg leading-none px-2"
              @click="activeId = null; activeSp = null"
            >
              &times;
            </button>
          </div>
          <div class="flex flex-wrap gap-2">
            <span
              v-for="(child, ci) in activeSp.children"
              :key="child"
              class="inline-flex items-center px-2.5 py-1 rounded-full text-[11px] font-medium bg-white/10 text-slate-200 border border-white/5 animate-stagger-in"
              :style="{ animationDelay: `${ci * 40}ms` }"
            >
              {{ child }}
            </span>
          </div>
        </div>
      </transition>
    </div>
  </section>
</template>

<style scoped>
.sp-node {
  background: rgba(9, 9, 11, 0.65);
  backdrop-filter: blur(4px);
  -webkit-backdrop-filter: blur(4px);
  border: 1px solid rgba(39, 39, 42, 0.5);
  border-radius: 20px;
  padding: 6px 16px;
  font-size: 11px;
  font-weight: 500;
  color: #94a3b8;
  cursor: pointer;
  transition: all 0.35s cubic-bezier(0.4, 0, 0.2, 1);
  white-space: nowrap;
}

.sp-node:hover {
  background: rgba(37, 99, 235, 0.15);
  border-color: rgba(37, 99, 235, 0.4);
  color: #f1f5f9;
  transform: translateY(-2px);
  box-shadow: 0 4px 20px rgba(37, 99, 235, 0.15);
}

.sp-node-active {
  background: #2563eb;
  color: #ffffff;
  border-color: #3b82f6;
  box-shadow: 0 0 24px rgba(37, 99, 235, 0.3);
}

.sp-node-active:hover {
  background: #2563eb;
  color: #ffffff;
  border-color: #3b82f6;
}

.sp-count {
  display: inline-block;
  background: rgba(255, 255, 255, 0.12);
  color: rgba(255, 255, 255, 0.6);
  font-size: 9px;
  padding: 1px 6px;
  border-radius: 8px;
  margin-left: 6px;
}
</style>
