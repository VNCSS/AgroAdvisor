# agro_advisor

A new Flutter project.

## Configuração do Gemini

Crie `gemini.local.json` na raiz do projeto com a chave do Google AI Studio.
Esse arquivo é ignorado pelo Git.

```json
{
  "GEMINI_API_KEY": "SUA_CHAVE_DO_GEMINI"
}
```

Para executar o app com a integração ativa, use o comando abaixo.

```sh
flutter run --dart-define-from-file=gemini.local.json
```
