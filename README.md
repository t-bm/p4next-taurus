# 🧩 Guia de Build e Deploy — perf-taurus

Este guia descreve o passo a passo completo para gerar e publicar a imagem Docker do **perf-taurus**, incluindo atualização dos `.jar`, build da imagem e push para o **ECR** (SP e N. Virginia).

---

## 🚀 Passo a Passo

### 1. Atualizar os arquivos `.jar`
Execute o script de atualização via **Git Bash**:

```bash
sh jarAtualiza.sh
```

> Esse script faz o download automático dos `.jar` necessários.

---

### 2. Gerar o `PerformaBackListener.jar`
No projeto **jmeterPneon**, exporte o pacote `com.performaNeon.backListener`:

1. Clique com o botão direito no pacote.  
2. Vá em **Export... → JAR File**.  
3. Gere o arquivo **PerformaBackListener.jar**.  
4. Copie/atualize o `.jar` gerado neste diretório.

> ⚙️ O jar do limitador de RPS é adicionado automaticamente pelo Taurus.

---

### 3. Ajustar line endings
Abra os arquivos **Dockerfile** e **load-test.sh** no **VS Code** e altere o tipo de final de linha para Unix:

- No canto inferior direito, altere de **CRLF** → **LF**  
- Salve os arquivos após a mudança.

---

### 4. Gerar a imagem Docker

```bash
docker build -f Dockerfile -t perf-taurus .
```

---

### 5. Confirmar a existência da imagem

```bash
docker images
```

---

### 6. Rodar o container (teste rápido)

```bash
docker run -e EXEC_ID='123' perf-taurus
```

---

### 7. Navegar dentro do container

```bash
docker run -it --entrypoint /bin/bash perf-taurus
```

---

### 8. Upload da imagem para o ECR

#### 📍 São Paulo (sa-east-1)

```bash
okta-aws qa ecr get-login-password --region sa-east-1 | docker login --username AWS --password-stdin xxxxxxxxxx.dkr.ecr.sa-east-1.amazonaws.com
docker tag perf-taurus:latest xxxxxxxxxx.dkr.ecr.sa-east-1.amazonaws.com/perf-ecrtaurus:latest
docker push xxxxxxxxxx.dkr.ecr.sa-east-1.amazonaws.com/perf-ecrtaurus:latest
```

#### 📍 Norte da Virgínia (us-east-1)

```bash
okta-aws qa ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin xxxxxxxxxx.dkr.ecr.us-east-1.amazonaws.com
docker tag perf-taurus:latest xxxxxxxxxx.dkr.ecr.us-east-1.amazonaws.com/perf-ecrtaurus:latest
docker push xxxxxxxxxx.dkr.ecr.us-east-1.amazonaws.com/perf-ecrtaurus:latest
```

---

## 💡 Dicas Úteis

### Executar comandos longos via `.sh`
Quando precisar executar comandos grandes, crie um arquivo `.sh` e rode via **Git Bash**:

```bash
#!/bin/bash
aws dynamodb --region sa-east-1 update-item \
	--table-name perf-tableTaskStatus \
	--key {\"execId\":{\"S\":\"124\"}} \
	--update-expression 'SET #status = :status, #exitCode = :exitCode' \
	--expression-attribute-names "{\"#status\":\"status\" , \"#exitCode\":\"exitCode\"}" \
	--expression-attribute-values "{\":status\":{\"S\":\"on\"}, \":exitCode\":{\"S\":\"123\"}}"
```

Para executar:

```bash
sh nome-do-arquivo.sh
```

---

📦 **Autor:** Equipe de Performance  
🕒 **Última atualização:** Outubro/2025
