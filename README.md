# CDN Demo — Cache de vídeo com Nginx

**Projeto de Elton Santos · Redes, infraestrutura e sistemas distribuídos**

Laboratório acadêmico desenvolvido para a disciplina de Sistemas Distribuídos. Compara a entrega de um arquivo de vídeo diretamente pela origem com a entrega por um proxy Nginx com cache, em uma rede de demonstração com MikroTik, Ubuntu Server e Docker Compose.

O repositório registra nove commits de Elton Santos, cobrindo a estrutura inicial, a configuração dos servidores, a simulação de latência e os ajustes de comunicação com a VM.

[Meu perfil](https://github.com/Elton-dev01) · [Compose](docker-compose.yml) · [Cache Nginx](cdn/nginx.conf) · [Servidor de origem](origem/nginx.conf)

[![CDN integration smoke test](https://github.com/Elton-dev01/cdn-demo/actions/workflows/cdn-smoke.yml/badge.svg?branch=main)](https://github.com/Elton-dev01/cdn-demo/actions/workflows/cdn-smoke.yml)

[Resultado do benchmark](#evidência-de-execução-automatizada) · [Reproduzir o laboratório](#preparação-e-execução) · [Decisões e limites](#decisões-e-limites-do-cache)

## Objetivo do experimento

Observar o que muda entre a primeira busca do vídeo na origem e uma requisição posterior atendida pelo cache. O cabeçalho X-Cache permite identificar MISS e HIT. O tempo até o primeiro byte ajuda a comparar os acessos.

A demonstração contém uma origem e um ponto de cache. Ela permite estudar o mecanismo básico de uma CDN, sem distribuir conteúdo por pontos geográficos diferentes.

## Minha atuação

| Entrega | Implementação |
| --- | --- |
| Ambiente | Docker Compose com dois serviços Nginx e rede bridge 172.20.0.0/24 |
| Endereçamento | Origem em 172.20.0.10 e cache em 172.20.0.20, com portas 8081 e 8080 no host |
| Simulação de distância | Script de inicialização com tc/netem para acrescentar 200 ms de atraso de saída na origem |
| Imagem da origem | Dockerfile baseado em nginx:alpine com iproute2 instalado |
| Cache reverso | proxy_cache com zona de metadados, validade de respostas 200 e uso de conteúdo antigo em determinadas falhas |
| Integração de rede | Ajustes do proxy_pass para alcançar a origem pelo IP da VM na rede MikroTik |
| Demonstração visual | Páginas distintas para origem e cache, ambas com acesso ao vídeo |
| Procedimento de observação | Comparação de cabeçalhos e tempo até o primeiro byte com curl |

## Topologia

~~~mermaid
flowchart LR
    C["Cliente HTTP"] --> H["Host Linux / VM"]
    H -->|":8081"| O["Origem Nginx · 172.20.0.10"]
    H -->|":8080"| P["Proxy Nginx · 172.20.0.20"]
    P -->|MISS · origem:80| O
    P <-->|HIT| D[("Cache local")]
    O --- N["tc/netem · 200 ms na saída"]
~~~

Na demonstração original, um MikroTik conecta o cliente à VM. No ambiente Compose reproduzível, o cliente também pode acessar diretamente o host local.

Os dois serviços estão na mesma rede Docker. O proxy usa por padrão o DNS interno do Compose (origem:80), evitando depender do endereço IP da VM. Para reproduzir a topologia histórica com MikroTik, é possível configurar o proxy para o endereço da VM e porta 8081.

## Estrutura

~~~text
cdn-demo/
├── .github/workflows/cdn-smoke.yml
├── scripts/benchmark.sh
├── docker-compose.yml
├── cdn/
│   ├── index.html
│   └── nginx.conf
└── origem/
    ├── dockerfile
    ├── index.html
    ├── init.sh
    └── nginx.conf
~~~

O arquivo origem/HMNARNH02.mp4 é uma entrada local do laboratório e está ignorado pelo Git.

## Preparação e execução

Os comandos abaixo usam um shell Linux na pasta do projeto. É necessário Docker com suporte a contêineres Linux e Compose v2. A origem requer NET_ADMIN para configurar tc dentro do contêiner.

1. Coloque um vídeo de teste que você tenha autorização para utilizar em origem/HMNARNH02.mp4. O nome é referenciado pelo Compose e pelas duas páginas HTML.
2. A configuração padrão utiliza http://origem:80, pelo DNS interno do Compose. Altere proxy_pass apenas se desejar reproduzir a topologia histórica da VM.
3. Confira se as portas 8080 e 8081 estão disponíveis e se a sub-rede 172.20.0.0/24 não conflita com a rede local.
4. Confira a configuração e inicie os serviços.

~~~bash
docker compose config --services
docker compose up -d --build
docker compose ps
docker compose exec -T origem nginx -t
docker compose exec -T cdn nginx -t
docker compose exec -T origem tc qdisc show dev eth0
~~~

O script origem/init.sh configura o atraso automaticamente. Confira a presença de netem na última saída. Evite executar outro tc qdisc add sobre a configuração já existente.

Abra http://localhost:8081 para a página da origem e http://localhost:8080 para a página do cache. Se o navegador estiver em outra máquina, substitua localhost pelo IP do host Docker acessível na rede.

## Vídeo sintético de teste

Para executar o laboratório sem depender de um vídeo externo, gere um arquivo de teste de 10 segundos com FFmpeg (se instalado):

~~~bash
ffmpeg -f lavfi -i testsrc2=size=640x360:rate=25 -t 10 -c:v libx264 -pix_fmt yuv420p origem/HMNARNH02.mp4
~~~

O arquivo está ignorado pelo Git. Utilize apenas mídia de teste que tenha autorização para usar.

## Benchmark automatizado

Depois que os contêineres estiverem prontos, use Bash e curl no host:

~~~bash
bash scripts/benchmark.sh 5 > resultados.csv
~~~

O script executa cinco grupos de requisições completas: origem, MISS e HIT, com um identificador único por amostra para evitar cache previamente aquecido. Valida HTTP 200 e o cabeçalho X-Cache e registra TTFB e tempo total em segundos no CSV. Um resultado inesperado interrompe a coleta com mensagem de erro; nesse caso, o CSV é parcial e não deve ser usado para conclusões. As URLs podem ser ajustadas pelas variáveis ORIGIN_URL e CACHE_URL.

## Evidência de execução automatizada

Em 23 de dezembro de 2026, o [GitHub Actions](https://github.com/Elton-dev01/cdn-demo/actions/runs/51408575435) executou o laboratório em Linux com Docker Compose, um vídeo sintético de 3 segundos e atraso de saída de 200 ms na origem. Todos os nove GETs retornaram HTTP 200; as três amostras de MISS e as três de HIT passaram nas verificações.

| Caminho | TTFB mediano | Tempo total mediano |
| --- | ---: | ---: |
| Origem | 400,730 ms | 801,066 ms |
| Cache MISS | 801,800 ms | 801,911 ms |
| Cache HIT | 0,525 ms | 0,651 ms |

As medianas são de três grupos, calculadas a partir dos valores em segundos nos logs do job e convertidas para milissegundos. Essa é uma evidência funcional no laboratório, não um teste de carga, comparação geográfica ou estimativa de desempenho de produção. O workflow em `.github/workflows/cdn-smoke.yml` repete a coleta com mídia sintética e falha se os estados de cache não corresponderem ao esperado.

## Comparação reproduzível

**Use a rota do vídeo.** A rota / do proxy entrega seu HTML local e não consulta o cache do arquivo.

Os exemplos fazem GET completo, descartando o corpo e preservando os cabeçalhos. Isso facilita comparar a mesma operação nas duas rotas.

~~~bash
# Origem direta
curl -sS -D - -o /dev/null   -w 'TTFB: %{time_starttransfer}s\nTotal: %{time_total}s\n'   http://localhost:8081/HMNARNH02.mp4

# Primeira busca pelo proxy
curl -sS -D - -o /dev/null   -w 'TTFB: %{time_starttransfer}s\nTotal: %{time_total}s\n'   http://localhost:8080/HMNARNH02.mp4

# Repita o GET somente depois de concluir o anterior
curl -sS -D - -o /dev/null   -w 'TTFB: %{time_starttransfer}s\nTotal: %{time_total}s\n'   http://localhost:8080/HMNARNH02.mp4
~~~

| Acesso | Sinal esperado | Interpretação |
| --- | --- | --- |
| Origem direta | X-Servidor: origem | Conteúdo buscado diretamente no servidor com atraso |
| Proxy com cache vazio | X-Cache: MISS | Conteúdo ainda precisa ser obtido da origem |
| Proxy com objeto válido em cache | X-Cache: HIT | Conteúdo servido da cópia armazenada |
| Página inicial do proxy | Sem X-Cache da rota MP4 | HTML servido localmente |

MISS é esperado quando o objeto não está no cache. Repetições podem encontrar um objeto previamente aquecido. Aguarde o GET terminar, use o mesmo endereço e compare diversas amostras. Navegadores podem enviar requisições parciais, cujo comportamento deve ser observado separadamente.

Os 200 ms são o atraso configurado na saída de rede da origem. Eles não garantem um TTFB exato. Tamanho do vídeo, estado do cache, rede, disco e escalonamento afetam os tempos. As medições do laboratório acima não representam um ganho fixo de desempenho.

![Gráfico comparativo do TTFB e tempo total mediano, em escala logarítmica](docs/portfolio/benchmark-latencia.png)

*Visualização dos resultados registrados no [benchmark em CI](https://github.com/Elton-dev01/cdn-demo/actions/runs/51408575435), com escala logarítmica para distinguir os três cenários. Não representa desempenho de produção.*

## Decisões e limites do cache

A configuração registrada usa uma zona de metadados de 10 MB, armazenamento em /tmp/cdn_cache, limite configurado de 4 GB e remoção por inatividade após 60 minutos. Respostas HTTP 200 têm validade de dez minutos. O cache pode servir uma cópia antiga em condições de erro, timeout ou atualização previstas na configuração.

O proxy ignora Cache-Control, Expires e Set-Cookie da origem para o experimento. Essa decisão permite armazenar o vídeo mesmo com os cabeçalhos de não armazenamento enviados pela origem. O cenário deve permanecer restrito a conteúdo público de teste. Uma aplicação com conteúdo privado exige outra política.

O cache fica no sistema de arquivos do contêiner, sem volume dedicado. Sua recriação pode remover os objetos. Não há, neste laboratório, balanceamento geográfico, HTTPS, métricas centralizadas ou invalidação automatizada.

## Diagnóstico e parada

| Sintoma | O que conferir |
| --- | --- |
| Erro ao montar o vídeo ou resposta 404 | Presença de um arquivo real no caminho local esperado |
| Resposta 502 pelo proxy | IP da VM, porta publicada e conectividade da CDN com a origem |
| Ausência de X-Cache | Uso da rota MP4, configuração carregada e status da resposta |
| Sem atraso observável | NET_ADMIN e saída de tc qdisc show |
| Primeiro acesso já resulta em HIT | Objeto já armazenado antes da medição |

~~~bash
docker compose logs --tail 50 origem cdn
docker compose stop
# Para retomar os mesmos contêineres
docker compose start
# Para encerrar e remover contêineres e rede do projeto
docker compose down
~~~

## Histórico de contribuições

Os nove commits abaixo são de Elton Santos. Os links apontam para as alterações anteriores a esta organização documental.

| Commit | Data | Evolução |
| --- | --- | --- |
| [d23b9fb](https://github.com/Elton-dev01/cdn-demo/commit/d23b9fb71ededa6d645d0939ba9b4adbf983a9a4) | 2026-06-07 | estrutura inicial projeto cdn |
| [15657d6](https://github.com/Elton-dev01/cdn-demo/commit/15657d604efd22934cf2c9c4dd082526832eaa84) | 2026-06-10 | alteracao padrao nginx |
| [199f83a](https://github.com/Elton-dev01/cdn-demo/commit/199f83aabefb983e87d03002eeff5f098c54a662) | 2026-06-10 | alteracoes nginx, docker-compose e video origem |
| [5d9eed3](https://github.com/Elton-dev01/cdn-demo/commit/5d9eed379299052bddf7d9c90495824842d55bec) | 2026-06-10 | script latencia aut e ajuste nginx |
| [693fa34](https://github.com/Elton-dev01/cdn-demo/commit/693fa342a527acddc962ec420d15f7da687e61c1) | 2026-06-10 | index.html CDN, separacao rotas de origem e proxy |
| [e925fd7](https://github.com/Elton-dev01/cdn-demo/commit/e925fd7a76425ad437273412a90f5615b111d319) | 2026-06-10 | enderecamento da vm no nginx |
| [59f4636](https://github.com/Elton-dev01/cdn-demo/commit/59f4636e9bdff4d403e4c545d4f8ba3632efffb5) | 2026-06-11 | atualizacao proxy_pass para ip da VM na rede Mikrotik |
| [da57030](https://github.com/Elton-dev01/cdn-demo/commit/da5703022f756c9f620e766b2b4588cc37df9803) | 2026-06-14 | dockerfile com iproute2 pre instalado na origem |
| [95c25b9](https://github.com/Elton-dev01/cdn-demo/commit/95c25b99cf45dafd3adcff8dc495a7a15096b9fe) | 2026-06-14 | ajustes finais |

## Aprendizados e evolução

O projeto conecta endereçamento de rede, execução em contêineres, proxy reverso, políticas de cache e simulação de latência. A comparação exige controlar a rota e o estado do cache para que o resultado seja interpretável.

Os próximos passos possíveis são parametrizar cenários externos, coletar medições reais com o benchmark, testar requisições parciais de vídeo e documentar o comportamento com a origem indisponível.

Esta organização foi baseada no código e no histórico. O workflow de integração executou os serviços e registrou as medições de laboratório acima. Para reproduzir localmente, é necessário fornecer ou gerar o vídeo de teste. A configuração padrão utiliza o DNS interno do Compose; o endereço da origem só precisa ser ajustado ao usar uma topologia externa.