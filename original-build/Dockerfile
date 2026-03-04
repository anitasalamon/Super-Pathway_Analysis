FROM rocker/r-ver:4.4.0

# Layer 1: System dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    libcurl4-openssl-dev \
    libxml2-dev \
    libssl-dev \
    libfontconfig1-dev \
    libfreetype6-dev \
    libpng-dev \
    zlib1g-dev \
    libharfbuzz-dev \
    libfribidi-dev \
    libtiff5-dev \
    libjpeg-dev \
    pandoc \
    && rm -rf /var/lib/apt/lists/*

# Layer 2: CRAN packages
RUN install2.r --error --skipinstalled \
    shiny \
    shinydashboard \
    shinyWidgets \
    colourpicker \
    DT \
    ggplot2 \
    dplyr \
    tidyr \
    plotly \
    RColorBrewer \
    readr \
    scales \
    cowplot \
    viridis \
    circlize \
    ggrepel \
    pheatmap \
    curl \
    readxl \
    httr2 \
    BiocManager

# Layer 3: Bioconductor packages
RUN Rscript -e "BiocManager::install(c('ComplexHeatmap', 'AnnotationDbi', 'org.Hs.eg.db', 'org.Mm.eg.db'), ask = FALSE, update = FALSE)"

# Layer 4: Project code
WORKDIR /app
COPY . .

EXPOSE 7000

CMD ["Rscript", "-e", "shiny::runApp('app', host='0.0.0.0', port=7000, launch.browser=FALSE)"]
