/** A list the server gives page by page: the pretend API cuts it like the server does. */
export const page = <T>(items: T[]) => ({ items, page: 1, pageSize: 20, totalCount: items.length, totalPages: 1 });
